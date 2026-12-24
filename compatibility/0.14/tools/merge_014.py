#!/usr/bin/env python3
"""Merge parallel-runtime, parallel-chrome (+runtime-fixes), parallel-ghostty, parallel-word (+swift-real if present),
PhotosUI (0.13), and StatusItemFix into a single conflict-free OpenMac 0.14 overlay by chaining LC_REEXPORT_DYLIB."""
import hashlib
import json
import os
import shutil
import struct
import subprocess
import sys
from pathlib import Path

# Root directories default to the original author layout; override with OPENMAC_WORK / OPENMAC_REPO.
_WORK = os.environ.get("OPENMAC_WORK", "/workspace/openmacos-work").rstrip("/")
_REPO = os.environ.get("OPENMAC_REPO", str(Path(__file__).resolve().parents[3])).rstrip("/")
SDK = Path(_WORK + "/sdk")
REEXPORT_PY = Path(_REPO + "/compatibility/0.9/Source/Sources/append-reexport.py")
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(_WORK + "/overlay-014")
PAYLOAD = OUT / "payload"


def get_macho_info(data: bytes):
    """Return (install_name, list_of_reexports) from thin x86_64 Mach-O."""
    magic, arch, _, kind, count, size, flags, _ = struct.unpack_from("<8I", data)
    if (magic, arch, kind) != (0xfeedfacf, 0x01000007, 6):
        return None, []
    cursor = 32
    install_name = None
    reexports = []
    for _ in range(count):
        cmd, length = struct.unpack_from("<2I", data, cursor)
        if cmd in (0xd, 0x8000001f):
            off = struct.unpack_from("<I", data, cursor + 8)[0]
            name = data[cursor + off:cursor + length].split(b"\0", 1)[0].decode()
            if cmd == 0xd:
                install_name = name
            else:
                reexports.append(name)
        cursor += length
    return install_name, reexports


def resolve_real_sdk_target(guest_target: str):
    """Follow symlinks inside SDK so we always patch the real Mach-O file, never breaking framework symlinks."""
    p = SDK / guest_target.lstrip("/")
    if not p.exists():
        return guest_target, None
    real = p.resolve()
    try:
        rel = "/" + str(real.relative_to(SDK.resolve()))
    except ValueError:
        rel = guest_target
    return rel, real


def find_payload_file(base_dir: Path, filename: str):
    for cand in [
        base_dir / "payload" / filename,
        base_dir / "out" / "payload" / filename,
        base_dir / "out" / filename,
        base_dir / filename,
    ]:
        if cand.is_file():
            return cand
    raise FileNotFoundError(f"Cannot find payload {filename} under {base_dir}")


def main():
    if OUT.exists():
        shutil.rmtree(OUT)
    PAYLOAD.mkdir(parents=True)

    # Track:
    # 1. standalone_files: target -> (src_path, filename, source_label)
    # 2. patched_reexports: real_sdk_target -> list of added reexport dylib paths (ordered, deduplicated)
    # 3. replaced_binaries: real_sdk_target -> (src_path, filename, source_label) for non-reexport replacements (e.g. SkyLight, MetricKit)
    standalone = {}
    patched_reexports = {}
    replaced_binaries = {}

    def record_reexport(guest_target: str, lib: str):
        real_target, real_path = resolve_real_sdk_target(guest_target)
        if real_path is None:
            print(f"  WARN: SDK target missing for reexport {guest_target} -> {lib}")
            return
        lst = patched_reexports.setdefault(real_target, [])
        if lib not in lst:
            lst.append(lib)

    def ingest_manifest(label: str, mf_path: Path, base_dir: Path):
        if not mf_path.is_file():
            print(f"  [SKIP] {label}: {mf_path} not found")
            return
        data = json.loads(mf_path.read_text())
        print(f"  [LOAD] {label}: {len(data.get('files', []))} files")
        for e in data.get("files", []):
            target = e["target"]
            if target == "/usr/bin/login" or target.startswith("/opt/openmac-compat/diagnostics/"):
                print(f"    [SKIP] {label}: keeping native PureDarwin /usr/bin/login")
                continue
            fname = e["file"]
            try:
                src = find_payload_file(base_dir, fname)
            except FileNotFoundError:
                print(f"    [SKIP] {label}: missing payload {fname}")
                continue
            real_target, sdk_path = resolve_real_sdk_target(target)
            if "previous" in e and sdk_path is not None:
                # Check if this is purely LC_REEXPORT_DYLIB additions on top of SDK original
                sdk_bytes = sdk_path.read_bytes()
                src_bytes = src.read_bytes()
                _, sdk_reex = get_macho_info(sdk_bytes)
                _, src_reex = get_macho_info(src_bytes)
                added = [r for r in src_reex if r not in sdk_reex]
                if added:
                    for r in added:
                        record_reexport(real_target, r)
                    continue
                else:
                    # Direct binary replacement (e.g., SkyLight patched binary)
                    replaced_binaries[real_target] = (src, fname, label)
                    continue
            # New / standalone file (or overriding an existing SDK stub like MetricKit/libsqlite3/libxml2)
            # Handle CoreTransferable overlap: prefer parallel-word or larger binary
            if target in standalone:
                old_src, _, old_lbl = standalone[target]
                if src.stat().st_size >= old_src.stat().st_size:
                    print(f"    [OVERLAP] {target}: preferring {label} ({src.stat().st_size}B) over {old_lbl} ({old_src.stat().st_size}B)")
                    standalone[target] = (src, fname, label)
                else:
                    print(f"    [OVERLAP] {target}: keeping {old_lbl} ({old_src.stat().st_size}B) over {label} ({src.stat().st_size}B)")
            else:
                standalone[target] = (src, fname, label)

        # Also process explicit reexport_wiring (e.g. parallel-ghostty)
        for rw in data.get("reexport_wiring", []):
            record_reexport(rw["framework"], rw["reexport"])

    def first_existing(paths):
        for p in paths:
            if p.is_file() or p.is_dir():
                return p
        return paths[0]

    repo014 = Path(_REPO) / "compatibility" / "0.14"
    # Ingest in clean order (NEVER ingesting 0.13 libSystem/CoreML/CoreMedia!)
    runtime_out = first_existing([
        Path(_WORK + "/parallel-runtime/out"),
        repo014 / "providers" / "runtime" / "out",
    ])
    ingest_manifest("parallel-runtime", runtime_out / "manifest-fragment.json", runtime_out)
    chrome_dir = first_existing([
        Path(_WORK + "/parallel-chrome"),
        repo014 / "providers" / "chrome",
    ])
    ingest_manifest("parallel-chrome", chrome_dir / "manifest-fragment.json", chrome_dir)
    chrome_rf = first_existing([
        Path(_WORK + "/parallel-chrome/runtime-fixes"),
        repo014 / "providers" / "chrome-runtime-fixes",
    ])
    ingest_manifest("parallel-chrome-runtime-fixes", chrome_rf / "manifest-runtime-fixes.json", chrome_rf)
    ghostty_dir = first_existing([
        Path(_WORK + "/parallel-ghostty"),
        repo014 / "providers" / "ghostty",
    ])
    ingest_manifest("parallel-ghostty", ghostty_dir / "manifest-fragment.json", ghostty_dir)
    word_dir = first_existing([
        Path(_WORK + "/parallel-word"),
        repo014 / "providers" / "word",
    ])
    ingest_manifest("parallel-word", word_dir / "manifest-fragment.json", word_dir)
    ingest_manifest("parallel-word-swift-real", Path(_WORK + "/parallel-word/swift-real/manifest-swift-real.json"), Path(_WORK + "/parallel-word/swift-real/out"))
    ingest_manifest("repo-word-swift-real", repo014 / "providers" / "word" / "swift-real" / "manifest-swift-real.json", repo014 / "providers" / "word" / "swift-real" / "out")

    # Override libOMW_System.dylib with our minimal 1-symbol version (backtrace_image_offsets only)
    # so it NEVER shadows PureDarwin 2026.12 libSystem.B.dylib (vm_page_mask, mach_msg_overwrite, vm_read, etc.)!
    min_sys = Path(_WORK + "/overlay-014-fixes/libOMW_System.dylib")
    if min_sys.is_file():
        standalone["/usr/lib/libOMW_System.dylib"] = (min_sys, "libOMW_System.dylib", "omw-system-minimal")

    # Add our AppKitRuntimeFixes (NSStatusItem _update, NSTitlebarAccessoryViewController identifier, NSToolbarItem bordered/navigational/title)
    status_fix = Path(_WORK + "/overlay-014-fixes/libOpenMacAppKitStatusItemFix.dylib")
    if not status_fix.is_file():
        status_fix = Path(_WORK + "/overlay-chrome-live/payload/libOpenMacAppKitStatusItemFix.dylib")
    if not status_fix.is_file():
        status_fix = Path(_REPO) / "compatibility" / "0.14" / "providers" / "out" / "libOpenMacAppKitStatusItemFix.dylib"
    if status_fix.is_file():
        standalone["/usr/lib/libOpenMacAppKitStatusItemFix.dylib"] = (status_fix, "libOpenMacAppKitStatusItemFix.dylib", "appkit-runtime-fixes")
        record_reexport("/System/Library/Frameworks/AppKit.framework/Versions/C/AppKit", "/usr/lib/libOpenMacAppKitStatusItemFix.dylib")

    # Integrate compile-verified missing-framework stubs. Never overwrite native PureDarwin frameworks.
    stub_overlay = Path(_WORK + "/framework-stubs-overlay")
    if not (stub_overlay / "manifest.json").is_file():
        stub_overlay = Path(_REPO) / "compatibility" / "0.14" / "apple-compat-audit" / "overlay"
    if (stub_overlay / "manifest.json").is_file():
        ingest_manifest("framework-stubs", stub_overlay / "manifest.json", stub_overlay)

    # Add PhotosUI from 0.13 (missing in PureDarwin 2026.12)
    pui = Path(_WORK + "/overlays/0.13/OpenMac-0.13-Test-Overlay/overlay/payload/PhotosUI")
    if pui.is_file() and "/System/Library/Frameworks/PhotosUI.framework/Versions/A/PhotosUI" not in standalone:
        standalone["/System/Library/Frameworks/PhotosUI.framework/Versions/A/PhotosUI"] = (pui, "PhotosUI", "openmac-0.13")

    manifest_files = []
    used_names = set()

    def unique_name(name: str):
        base = name
        i = 2
        while name in used_names:
            name = f"{base}.{i}"
            i += 1
        used_names.add(name)
        return name

    # Emit standalone files
    for target, (src, fname, label) in sorted(standalone.items()):
        out_name = unique_name(fname)
        dst = PAYLOAD / out_name
        shutil.copy2(src, dst)
        entry = {
            "file": out_name,
            "target": target,
            "sha256": hashlib.sha256(dst.read_bytes()).hexdigest(),
        }
        # If target already exists in SDK, record previous sha256 so stage script knows it replaces an existing file
        sdk_p = SDK / target.lstrip("/")
        if sdk_p.is_file() and not sdk_p.is_symlink():
            entry["previous"] = hashlib.sha256(sdk_p.read_bytes()).hexdigest()
        manifest_files.append(entry)

    # Emit direct binary replacements (e.g., SkyLight)
    for target, (src, fname, label) in sorted(replaced_binaries.items()):
        if target in patched_reexports:
            print(f"  NOTE: {target} has both direct replacement ({label}) and reexports; chaining reexports onto replacement")
            base_path = src
        else:
            out_name = unique_name(fname)
            dst = PAYLOAD / out_name
            shutil.copy2(src, dst)
            sdk_p = SDK / target.lstrip("/")
            manifest_files.append({
                "file": out_name,
                "target": target,
                "sha256": hashlib.sha256(dst.read_bytes()).hexdigest(),
                "previous": hashlib.sha256(sdk_p.read_bytes()).hexdigest(),
            })

    # Emit sequentially re-export-chained frameworks
    for target, reexports in sorted(patched_reexports.items()):
        sdk_p = (SDK / target.lstrip("/")).resolve()
        orig_sha = hashlib.sha256(sdk_p.read_bytes()).hexdigest()
        chrome_sys = Path(_WORK + "/parallel-chrome/runtime-fixes/out/payload/libSystem.B.dylib")
        if target == "/usr/lib/libSystem.B.dylib" and chrome_sys.is_file():
            cur_bytes = chrome_sys.read_bytes()
        elif target in replaced_binaries:
            cur_bytes = replaced_binaries[target][0].read_bytes()
        else:
            cur_bytes = sdk_p.read_bytes()
        install_id, existing_reex = get_macho_info(cur_bytes)
        out_name = unique_name(Path(target).name)
        dst = PAYLOAD / out_name
        dst.write_bytes(cur_bytes)
        needed = [lib for lib in reexports if lib not in existing_reex]
        applied = []
        # Try chaining directly first; if header padding runs out, collapse all needed reexports into a single hub dylib!
        failed = False
        for lib in needed:
            cur_sha = hashlib.sha256(dst.read_bytes()).hexdigest()
            tmp = PAYLOAD / (out_name + ".tmp")
            r = subprocess.run(["python3", str(REEXPORT_PY), str(dst), str(tmp), cur_sha, install_id, lib],
                               capture_output=True, text=True)
            if r.returncode == 0:
                tmp.replace(dst)
                existing_reex.append(lib)
                applied.append(lib)
            else:
                tmp.unlink(missing_ok=True)
                if "insufficient unused load-command space" in r.stderr and len(needed) > 1:
                    failed = True
                    break
                print(f"  ERROR chaining {lib} onto {target}: {r.stderr.strip()}")
                raise RuntimeError(r.stderr)
        if failed:
            # Reset dst to original cur_bytes, chain needed[1:] onto needed[0] via append-reexport.py,
            # and add ONLY needed[0] to dst! (Avoids ld64.lld duplicate LC_LOAD_DYLIB + LC_REEXPORT_DYLIB.)
            dst.write_bytes(cur_bytes)
            first_lib = needed[0]
            first_entry = next(e for e in manifest_files if e["target"] == first_lib)
            first_path = PAYLOAD / first_entry["file"]
            first_id, first_reex = get_macho_info(first_path.read_bytes())
            for extra in needed[1:]:
                if extra not in first_reex:
                    fsha = hashlib.sha256(first_path.read_bytes()).hexdigest()
                    ftmp = PAYLOAD / (first_entry["file"] + ".tmp")
                    subprocess.run(["python3", str(REEXPORT_PY), str(first_path), str(ftmp), fsha, first_id, extra], check=True)
                    ftmp.replace(first_path)
                    first_reex.append(extra)
            first_entry["sha256"] = hashlib.sha256(first_path.read_bytes()).hexdigest()
            cur_sha = hashlib.sha256(dst.read_bytes()).hexdigest()
            tmp = PAYLOAD / (out_name + ".tmp")
            subprocess.run(["python3", str(REEXPORT_PY), str(dst), str(tmp), cur_sha, install_id, first_lib], check=True)
            tmp.replace(dst)
            applied = [first_lib + " -> (" + ", ".join(Path(x).name for x in needed[1:]) + ")"]
        if target == "/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI":
            patch_swiftui = Path(_WORK + "/parallel-ghostty/patch-swiftui-vtable-export.py")
            if patch_swiftui.is_file():
                subprocess.run(["python3", str(patch_swiftui), str(dst), str(dst)], check=True)
                print("  [PATCH] SwiftUI export trie: added NSHostingView.init(coder:rootView:)Tq -> 0x123f68")
        if target == "/System/Library/Frameworks/AppKit.framework/Versions/A/AppKit":
            ab = bytearray(dst.read_bytes())
            if bytes(ab[0x3e0f0:0x3e0f8]) == bytes.fromhex("554889e54883ec30"):
                ab[0x3e0f0] = 0xc3  # retq: neutralize unimplemented NSDrawThreePartImage NSException
                dst.write_bytes(ab)
                print("  [PATCH] AppKit _NSDrawThreePartImage (0x3e0f0): neutralized unimplemented NSException -> retq")
        print(f"  [CHAIN] {target} (+{len(applied)} reexports: {', '.join(Path(x).name for x in applied)})")
        manifest_files.append({
            "file": out_name,
            "target": target,
            "sha256": hashlib.sha256(dst.read_bytes()).hexdigest(),
            "previous": orig_sha,
        })

    (OUT / "manifest.json").write_text(json.dumps({"format": 1, "files": manifest_files}, indent=2) + "\n")
    print(f"=== MERGE COMPLETE: {len(manifest_files)} files written to {OUT} ===")

if __name__ == "__main__":
    main()
