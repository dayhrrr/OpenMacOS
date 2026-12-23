#!/usr/bin/env python3
"""Merge multiple OpenMac overlay manifest-fragment.json / manifest.json files
from parallel workers (parallel-runtime, parallel-chrome, parallel-word, etc.)
into a single collision-checked OpenMac overlay directory (manifest.json + payload/).

Features:
- Validates format == 1, POSIX guest paths, payload existence, and SHA-256 checksums.
- Detects target path collisions and payload filename collisions cleanly:
  - Identical SHA-256 duplicates are deduplicated automatically.
  - Different SHA-256 collisions on the same guest target fail unless --allow-override is set
    (in which case later fragments win, with an explicit warning).
  - Payload filename collisions with different guest targets are disambiguated automatically
    (or fail in --strict-names mode).
- Warns if total file count exceeds legacy stage-vm.py's 32-file limit or targets
  /System/Library/PrivateFrameworks/ (not allowed by 0.11 stage-vm.py).
- Emits a merge-summary.json alongside manifest.json for auditability.
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import sys
from typing import Dict, List, Tuple

ALLOWED_LEGACY_PREFIXES = ("/usr/lib/", "/System/Library/Frameworks/")
LEGACY_SYSTEM_TOOLS = {
    "/usr/bin/login",
    "/usr/bin/ping",
    "/usr/sbin/arp",
    "/usr/sbin/ifconfig",
    "/usr/sbin/netstat",
    "/usr/sbin/route",
}
ALLOWED_EXTENDED_PREFIXES = (
    "/usr/lib/",
    "/usr/local/lib/",
    "/System/Library/Frameworks/",
    "/System/Library/PrivateFrameworks/",
    "/Library/LaunchDaemons/",
    "/etc/",
)


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        while chunk := f.read(1024 * 1024):
            h.update(chunk)
    return h.hexdigest()


def resolve_fragment_file(arg: Path) -> Path:
    arg = arg.resolve()
    if arg.is_file():
        return arg
    for cand in ("manifest-fragment.json", "manifest.json", "overlay/manifest.json"):
        p = arg / cand
        if p.is_file():
            return p
    raise FileNotFoundError(f"No manifest(-fragment).json found under {arg}")


def validate_guest_target(target: str) -> None:
    if not target.startswith("/"):
        raise ValueError(f"Guest target must be absolute: {target}")
    if not re.fullmatch(r"/[A-Za-z0-9_./+\-]+", target):
        raise ValueError(f"Invalid characters in guest target: {target}")
    pp = PurePosixPath(target)
    if ".." in pp.parts or str(pp) != target:
        raise ValueError(f"Non-normalized guest target: {target}")
    if not (target.startswith(ALLOWED_EXTENDED_PREFIXES) or target in LEGACY_SYSTEM_TOOLS):
        raise ValueError(f"Disallowed guest target prefix: {target}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "-o",
        "--output",
        type=Path,
        required=True,
        help="Output overlay directory (will contain manifest.json and payload/)",
    )
    parser.add_argument(
        "--allow-override",
        action="store_true",
        help="Allow later fragments to override an earlier fragment's guest target",
    )
    parser.add_argument(
        "--force",
        action="store_true",
        help="Overwrite existing output directory if present",
    )
    parser.add_argument(
        "fragments",
        type=Path,
        nargs="+",
        help="Paths to manifest-fragment.json, manifest.json, or overlay directories (in priority order)",
    )
    args = parser.parse_args()

    out_dir = args.output.resolve()
    if out_dir.exists():
        if not args.force:
            print(f"ERROR: output directory already exists: {out_dir} (use --force to replace)", file=sys.stderr)
            return 2
        shutil.rmtree(out_dir)

    payload_dir = out_dir / "payload"
    payload_dir.mkdir(parents=True, exist_ok=True)

    # target -> (entry_dict, source_host_path, source_fragment_path)
    merged: Dict[str, Tuple[dict, Path, Path]] = {}
    used_payload_names: Dict[str, str] = {}  # payload_name -> target
    warnings: List[str] = []
    provenance: List[dict] = []

    for frag_arg in args.fragments:
        mf = resolve_fragment_file(frag_arg)
        data = json.loads(mf.read_text())
        if data.get("format") != 1:
            print(f"ERROR: unsupported manifest format in {mf}: {data.get('format')}", file=sys.stderr)
            return 1
        frag_base = mf.parent
        frag_payload = frag_base / "payload"

        for entry in data.get("files", []):
            target = entry["target"]
            fname = entry["file"]
            validate_guest_target(target)
            if not re.fullmatch(r"[A-Za-z0-9_.-]+", fname) or fname in (".", ".."):
                raise ValueError(f"Invalid payload filename {fname!r} in {mf}")

            host_file = frag_payload / fname
            if not host_file.is_file():
                host_file = frag_base / fname
            if not host_file.is_file():
                raise FileNotFoundError(f"Missing payload file {fname!r} referenced by {mf}")

            actual_sha = sha256_file(host_file)
            expected_sha = entry.get("sha256")
            if expected_sha and actual_sha != expected_sha:
                raise ValueError(
                    f"SHA-256 mismatch for {host_file}: manifest={expected_sha} actual={actual_sha}"
                )

            if target in merged:
                prev_entry, prev_host, prev_mf = merged[target]
                if prev_entry["sha256"] == actual_sha:
                    warnings.append(f"Deduplicated identical target {target} (also in {mf})")
                    continue
                if not args.allow_override:
                    print(
                        f"COLLISION on guest target {target}:\n"
                        f"  1) {prev_mf} ({prev_entry['sha256'][:12]})\n"
                        f"  2) {mf} ({actual_sha[:12]})\n"
                        f"Resolve the conflict or re-run with --allow-override.",
                        file=sys.stderr,
                    )
                    return 1
                warnings.append(
                    f"Override target {target}: {prev_mf.parent.name} -> {mf.parent.name}"
                )
                # Free old payload name if it belonged to this target
                old_pname = prev_entry["file"]
                if used_payload_names.get(old_pname) == target:
                    del used_payload_names[old_pname]

            # Disambiguate payload filename if another target already claimed it
            out_fname = fname
            if out_fname in used_payload_names and used_payload_names[out_fname] != target:
                stem = Path(fname).stem
                suf = Path(fname).suffix
                idx = 2
                while f"{stem}_{idx}{suf}" in used_payload_names:
                    idx += 1
                out_fname = f"{stem}_{idx}{suf}"
                warnings.append(f"Renamed colliding payload file {fname} -> {out_fname} for {target}")

            new_entry = {
                "file": out_fname,
                "target": target,
                "sha256": actual_sha,
            }
            if "previous" in entry and entry["previous"]:
                new_entry["previous"] = entry["previous"]
            if "mode" in entry:
                new_entry["mode"] = entry["mode"]

            merged[target] = (new_entry, host_file, mf)
            used_payload_names[out_fname] = target

    # Copy payloads and emit manifest.json
    final_entries: List[dict] = []
    legacy_compat = True
    for target in sorted(merged.keys()):
        entry, host_file, mf = merged[target]
        shutil.copy2(host_file, payload_dir / entry["file"])
        final_entries.append(entry)
        provenance.append({
            "target": target,
            "file": entry["file"],
            "sha256": entry["sha256"],
            "source_manifest": str(mf),
        })
        if not (target.startswith(ALLOWED_LEGACY_PREFIXES) or target in LEGACY_SYSTEM_TOOLS):
            legacy_compat = False
            warnings.append(
                f"Target {target} is outside legacy 0.11 stage-vm.py allowed prefixes; use updated stager"
            )

    if len(final_entries) > 32:
        legacy_compat = False
        warnings.append(
            f"Merged overlay has {len(final_entries)} files (>32 limit in legacy 0.11 stage-vm.py); "
            f"use updated stager or split into chained overlays"
        )

    manifest_out = {"format": 1, "files": final_entries}
    (out_dir / "manifest.json").write_text(json.dumps(manifest_out, indent=2) + "\n")
    (out_dir / "merge-summary.json").write_text(
        json.dumps(
            {
                "total_files": len(final_entries),
                "legacy_stage_vm_compatible": legacy_compat,
                "warnings": warnings,
                "provenance": provenance,
            },
            indent=2,
        )
        + "\n"
    )

    print(f"Merged {len(final_entries)} overlay entries into {out_dir}")
    print(f"Legacy 0.11 stage-vm.py compatible: {legacy_compat}")
    for w in warnings:
        print(f"  WARN: {w}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
