#!/usr/bin/env python3
"""Copy compile-verified framework stubs into an overlay payload + manifest.

Never overwrites native PureDarwin frameworks. Skips a stub when its install
target already exists in the SDK, or when a required re-export is missing.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
from pathlib import Path

HERE = Path(__file__).resolve().parent
AUDIT = HERE.parent
PROTECTED = {
    "libSystem.B.dylib", "CoreMedia", "CoreML", "MetricKit", "SecurityInterface",
}


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def sdk_has(sdk: Path, install_name: str) -> bool:
    rel = install_name.lstrip("/")
    p = sdk / rel
    return p.exists()


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sdk", default=os.environ.get("OPENMAC_SDK", "/workspace/openmacos-work/sdk"))
    ap.add_argument("--generated", default=str(AUDIT / "generated"))
    ap.add_argument("-o", "--output", default=str(AUDIT / "overlay"))
    args = ap.parse_args()
    sdk = Path(args.sdk)
    generated = Path(args.generated)
    out = Path(args.output)
    payload = out / "payload"
    if out.exists():
        shutil.rmtree(out)
    payload.mkdir(parents=True)

    files = []
    skipped = []
    specs = sorted((AUDIT / "specs").glob("[A-Z_]*.json"))
    for spec_path in specs:
        spec = json.loads(spec_path.read_text())
        fw = spec["framework"]
        install = spec["install_name"]
        built = generated / fw / fw
        if not built.is_file():
            skipped.append({"framework": fw, "reason": "not built"})
            continue
        if Path(install).name in PROTECTED:
            skipped.append({"framework": fw, "reason": "protected native library"})
            continue
        if sdk_has(sdk, install):
            skipped.append({"framework": fw, "reason": "native SDK already provides this install_name"})
            continue
        missing_re = [r for r in spec.get("reexport", []) if not sdk_has(sdk, r) and not (generated / Path(r).name / Path(r).name).is_file()]
        # Allow re-export of another stub we are also installing, or a local OpenMac PhotosUI.
        still_missing = []
        photosui_local = AUDIT / "inventory" / "overlay-bins" / "PhotosUI"
        for r in missing_re:
            other = Path(r).name
            if (generated / other / other).is_file():
                continue
            if other == "PhotosUI" and photosui_local.is_file():
                continue
            still_missing.append(r)
        if still_missing:
            skipped.append({"framework": fw, "reason": "missing reexport target", "targets": still_missing})
            continue
        dest_name = fw
        dest = payload / dest_name
        shutil.copy2(built, dest)
        files.append({
            "file": dest_name,
            "target": install,
            "sha256": sha256(dest),
            "classification": "placeholder",
        })

    photosui_local = AUDIT / "inventory" / "overlay-bins" / "PhotosUI"
    photosui_target = "/System/Library/Frameworks/PhotosUI.framework/Versions/A/PhotosUI"
    if photosui_local.is_file() and not sdk_has(sdk, photosui_target):
        dest = payload / "PhotosUI"
        shutil.copy2(photosui_local, dest)
        files.append({
            "file": "PhotosUI",
            "target": photosui_target,
            "sha256": sha256(dest),
            "classification": "partially implemented",
        })

    # Thin companions install under /usr/lib and do not replace native frameworks.
    thin_root = generated / "thin-companions"
    if thin_root.is_dir():
        for d in sorted(thin_root.iterdir()):
            built = d / d.name
            if not built.is_file():
                continue
            dest = payload / d.name
            shutil.copy2(built, dest)
            files.append({
                "file": d.name,
                "target": f"/usr/lib/{d.name}.dylib" if not d.name.endswith(".dylib") else f"/usr/lib/{d.name}",
                "sha256": sha256(dest),
                "classification": "placeholder",
            })

    manifest = {
        "format": 1,
        "files": files,
        "skipped": skipped,
        "note": "All entries are compile-verified clean-room stubs or thin companions. Default-return stubs are classified placeholder, never complete.",
    }
    (out / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"integrated {len(files)} stub artifacts, skipped {len(skipped)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
