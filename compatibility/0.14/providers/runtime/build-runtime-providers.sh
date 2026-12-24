#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Paths default to this checkout; override with OPENMAC_SDK / OPENMAC_REPO / OPENMAC_WORK.
SDK="${1:-${OPENMAC_SDK:-${OPENMAC_WORK:-/workspace/openmacos-work}/sdk}}"
OUT="${2:-$HERE/out}"
REPO="${OPENMAC_REPO:-$(cd "$HERE/../../../.." && pwd)}"
PROV_DIR="$HERE"
COMPILER="${CLANG:-clang-19}"
LINKER="${LD64:-ld64.lld-19}"

SDK="$(realpath "$SDK")"
OUT="$(realpath -m "$OUT")"
OBJ="$(mktemp -d)"
trap 'rm -rf "$OBJ"' EXIT

PAYLOAD="$OUT/payload"
mkdir -p "$PAYLOAD"

FRAMEWORKS="$SDK/System/Library/Frameworks"
AVAIL="$REPO/compatibility/0.9/Source/Sources/availability-compat.h"
APPEND_REEXPORT="$REPO/compatibility/0.9/Source/Sources/append-reexport.py"

CC_FLAGS=(
    "$COMPILER" -target x86_64-apple-macos26.5 -O2 -fPIC -fblocks
    -isystem "$SDK/usr/include" -F "$FRAMEWORKS" -include "$AVAIL"
    -D_DARWIN_C_SOURCE -D__DARWIN_ONLY_UNIX_CONFORMANCE=1
    -Wno-nullability-completeness -Wno-literal-range -Wno-deprecated-declarations
)
LD_BASE=(
    "$LINKER" -arch x86_64 -platform_version macos 26.5 26.5
    -dylib -no_fixup_chains -syslibroot "$SDK"
)

SYS="$SDK/usr/lib/libSystem.B.dylib"
CF="$SDK/usr/lib/libCoreFoundation.dylib"
OBJC="$SDK/usr/lib/libobjc.A.dylib"
FND="$SDK/usr/lib/libFoundation.dylib"
CG="$SDK/usr/lib/libCoreGraphicsObjC.dylib"
APPKIT_A="$SDK/System/Library/Frameworks/AppKit.framework/Versions/A/AppKit"
IMAGEIO="$SDK/System/Library/Frameworks/ImageIO.framework/Versions/A/ImageIO"

TARGETS="$OBJ/targets.tsv"
: > "$TARGETS"

link_dylib() {
    local name="$1" install_name="$2"
    shift 2
    "${LD_BASE[@]}" -install_name "$install_name" -compatibility_version 1.0 -current_version 1.0 "$@" -o "$PAYLOAD/$name"
    printf '%s\t%s\n' "$name" "$install_name" >> "$TARGETS"
}

reexport_into() {
    local orig_rel="$1" out_name="$2" id_name="$3" reexport_lib="$4"
    local orig="$SDK/${orig_rel#/}"
    local sha
    sha="$(sha256sum "$orig" | awk '{print $1}')"
    python3 "$APPEND_REEXPORT" "$orig" "$PAYLOAD/$out_name" "$sha" "$id_name" "$reexport_lib"
    printf '%s\t%s\t%s\n' "$out_name" "$orig_rel" "$sha" >> "$TARGETS"
}

# 1. CoreGraphics shared additions
"${CC_FLAGS[@]}" -c "$PROV_DIR/SharedCoreGraphics.c" -o "$OBJ/SharedCoreGraphics.o"
link_dylib libOpenMacSharedCoreGraphics.dylib /usr/lib/libOpenMacSharedCoreGraphics.dylib "$OBJ/SharedCoreGraphics.o" "$CG" "$CF" "$SYS"
reexport_into /usr/lib/libCoreGraphicsObjC.dylib libCoreGraphicsObjC.dylib /usr/lib/libCoreGraphicsObjC.dylib /usr/lib/libOpenMacSharedCoreGraphics.dylib

# 2. ImageIO shared additions
"${CC_FLAGS[@]}" -c "$PROV_DIR/SharedImageIO.c" -o "$OBJ/SharedImageIO.o"
link_dylib libOpenMacSharedImageIO.dylib /usr/lib/libOpenMacSharedImageIO.dylib "$OBJ/SharedImageIO.o" "$IMAGEIO" "$CF" "$SYS"
reexport_into /System/Library/Frameworks/ImageIO.framework/Versions/A/ImageIO ImageIO /System/Library/Frameworks/ImageIO.framework/Versions/A/ImageIO /usr/lib/libOpenMacSharedImageIO.dylib

# 3. OpenGL shared additions
"${CC_FLAGS[@]}" -c "$PROV_DIR/SharedOpenGL.c" -o "$OBJ/SharedOpenGL.o"
link_dylib libOpenMacSharedOpenGL.dylib /usr/lib/libOpenMacSharedOpenGL.dylib "$OBJ/SharedOpenGL.o" "$SYS"
reexport_into /System/Library/Frameworks/OpenGL.framework/Versions/A/OpenGL OpenGL /System/Library/Frameworks/OpenGL.framework/Versions/A/OpenGL /usr/lib/libOpenMacSharedOpenGL.dylib

# 4. Accelerate shared additions (vImage + vBigNum)
"${CC_FLAGS[@]}" -c "$PROV_DIR/SharedAccelerate.c" -o "$OBJ/SharedAccelerate.o"
link_dylib libOpenMacSharedAccelerate.dylib /usr/lib/libOpenMacSharedAccelerate.dylib "$OBJ/SharedAccelerate.o" "$SYS"
reexport_into /System/Library/Frameworks/Accelerate.framework/Versions/A/Accelerate Accelerate /System/Library/Frameworks/Accelerate.framework/Versions/A/Accelerate /usr/lib/libOpenMacSharedAccelerate.dylib

# 5. CFNetwork shared additions
"${CC_FLAGS[@]}" -c "$PROV_DIR/SharedCFNetwork.c" -o "$OBJ/SharedCFNetwork.o"
link_dylib libOpenMacSharedCFNetwork.dylib /usr/lib/libOpenMacSharedCFNetwork.dylib "$OBJ/SharedCFNetwork.o" "$CF" "$SYS"
reexport_into /System/Library/Frameworks/CFNetwork.framework/Versions/A/CFNetwork CFNetwork /System/Library/Frameworks/CFNetwork.framework/Versions/A/CFNetwork /usr/lib/libOpenMacSharedCFNetwork.dylib

# 6. CoreServices shared additions
"${CC_FLAGS[@]}" -c "$PROV_DIR/SharedCoreServices.c" -o "$OBJ/SharedCoreServices.o"
link_dylib libOpenMacSharedCoreServices.dylib /usr/lib/libOpenMacSharedCoreServices.dylib "$OBJ/SharedCoreServices.o" "$SYS"
reexport_into /System/Library/Frameworks/CoreServices.framework/Versions/A/CoreServices CoreServices /System/Library/Frameworks/CoreServices.framework/Versions/A/CoreServices /usr/lib/libOpenMacSharedCoreServices.dylib

# 7. AppKit shared C/ObjC additions (non-Swift, non-NSWorkspace)
"${CC_FLAGS[@]}" -fobjc-arc -c "$PROV_DIR/SharedAppKit.m" -o "$OBJ/SharedAppKit.o"
link_dylib libOpenMacSharedAppKit.dylib /usr/lib/libOpenMacSharedAppKit.dylib "$OBJ/SharedAppKit.o" "$APPKIT_A" "$FND" "$CF" "$OBJC" "$SYS"
reexport_into /System/Library/Frameworks/AppKit.framework/Versions/C/AppKit AppKit /System/Library/Frameworks/AppKit.framework/Versions/C/AppKit /usr/lib/libOpenMacSharedAppKit.dylib

# 8. MetalPerformanceShaders shared ObjC additions
"${CC_FLAGS[@]}" -fobjc-arc -c "$PROV_DIR/SharedMPS.m" -o "$OBJ/SharedMPS.o"
link_dylib libOpenMacSharedMPS.dylib /usr/lib/libOpenMacSharedMPS.dylib "$OBJ/SharedMPS.o" "$FND" "$CF" "$OBJC" "$SYS"
reexport_into /System/Library/Frameworks/MetalPerformanceShaders.framework/Versions/A/MetalPerformanceShaders MetalPerformanceShaders /System/Library/Frameworks/MetalPerformanceShaders.framework/Versions/A/MetalPerformanceShaders /usr/lib/libOpenMacSharedMPS.dylib

# Generate manifest-fragment.json
python3 - "$PAYLOAD" "$TARGETS" "$OUT/manifest-fragment.json" <<'PY'
import hashlib, json, sys
from pathlib import Path

payload = Path(sys.argv[1])
targets = Path(sys.argv[2])
out_mf = Path(sys.argv[3])
entries = []
for line in targets.read_text().splitlines():
    parts = line.split("\t")
    name, install_name = parts[0], parts[1]
    entry = {
        "file": name,
        "target": install_name,
        "sha256": hashlib.sha256((payload / name).read_bytes()).hexdigest(),
    }
    if len(parts) > 2 and parts[2]:
        entry["previous"] = parts[2]
    entries.append(entry)

out_mf.write_text(json.dumps({"format": 1, "files": entries}, indent=2) + "\n")
print(f"Wrote {len(entries)} entries to {out_mf}")
PY
