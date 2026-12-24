#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Paths default to this checkout; override with OPENMAC_SDK / OPENMAC_REPO / OPENMAC_WORK.
# Sources live next to this script in the repository (parallel-word/providers in the original work tree).
ROOT="${OPENMAC_WORD_DIR:-$HERE}"
if [ -d "$ROOT/providers" ]; then PROVIDERS="$ROOT/providers"; else PROVIDERS="$ROOT"; fi
SDK="${OPENMAC_SDK:-${OPENMAC_WORK:-/workspace/openmacos-work}/sdk}"
OPENMAC_REPO="${OPENMAC_REPO:-$(cd "$HERE/../../../.." && pwd)}"
AVAIL="$OPENMAC_REPO/compatibility/0.9/Source/Sources/availability-compat.h"
APPEND="$OPENMAC_REPO/compatibility/0.9/Source/Sources/append-reexport.py"
OUT="$ROOT/out"
OBJ="$ROOT/obj"
mkdir -p "$OUT" "$OBJ"

# 1. Generate Swift ABI shims from audit JSON
python3 "$PROVIDERS/gen_swift_shims.py"

FW="$SDK/System/Library/Frameworks"
SYS="$SDK/usr/lib/libSystem.B.dylib"
OBJC="$SDK/usr/lib/libobjc.A.dylib"
CF="$SDK/usr/lib/libCoreFoundation.dylib"
FOUND=("$SYS" "$OBJC" "$SDK/usr/lib/libFoundation.dylib")
CG="$FW/CoreGraphics.framework/Versions/A/CoreGraphics"
APPKIT="$FW/AppKit.framework/Versions/C/AppKit"
IMAGEIO="$FW/ImageIO.framework/Versions/A/ImageIO"

CC=(clang-19 -target x86_64-apple-macos26.5 -O2 -fPIC -fblocks
    -isystem "$SDK/usr/include" -F "$FW" -include "$AVAIL"
    -D_DARWIN_C_SOURCE -D__DARWIN_ONLY_UNIX_CONFORMANCE=1
    -Wno-nullability-completeness -Wno-literal-range -Wno-deprecated-declarations -Wno-swift-name-attribute)
LD=(ld64.lld-19 -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -syslibroot "$SDK")

MANIFEST_TSV="$OBJ/manifest.tsv"
: > "$MANIFEST_TSV"

link_dylib() {
    local file=$1 install_name=$2
    shift 2
    "${LD[@]}" -dylib -install_name "$install_name" -compatibility_version 1 -current_version 1 "$@" -o "$OUT/$file"
    printf '%s	%s	
' "$file" "$install_name" >> "$MANIFEST_TSV"
}

reexport_sdk() {
    local out_file=$1 sdk_target=$2 companion_install=$3
    local src
    src=$(realpath "$SDK$sdk_target")
    local sha ident
    sha=$(sha256sum "$src" | awk '{print $1}')
    ident=$(python3 -c 'import struct, sys; d=open(sys.argv[1],"rb").read(); _,_,_,_,cnt,_,_,_=struct.unpack_from("<8I",d); c=32
for _ in range(cnt):
 cmd,l=struct.unpack_from("<2I",d,c)
 if cmd==0xd: o=struct.unpack_from("<I",d,c+8)[0]; print(d[c+o:c+l].split(b"\0",1)[0].decode()); break
 c+=l' "$src")
    python3 "$APPEND" "$src" "$OUT/$out_file" "$sha" "$ident" "$companion_install"
    printf '%s\t%s\t%s\n' "$out_file" "$sdk_target" "$sha" >> "$MANIFEST_TSV"
}

# Record already-built real third-party dylibs (SQLite 3.47.2 & libxml2 2.13.5)
if [[ -f "$OUT/libsqlite3.dylib" ]]; then
    printf '%s	%s	
' "libsqlite3.dylib" "/usr/lib/libsqlite3.dylib" >> "$MANIFEST_TSV"
fi
if [[ -f "$OUT/libxml2.2.dylib" ]]; then
    printf '%s	%s	
' "libxml2.2.dylib" "/usr/lib/libxml2.2.dylib" >> "$MANIFEST_TSV"
fi

# 2. Standalone missing libraries & enhanced MetricKit
"${CC[@]}" -c "$PROVIDERS/MetricKit.m" -o "$OBJ/MetricKit.o"
link_dylib MetricKit /System/Library/Frameworks/MetricKit.framework/Versions/A/MetricKit "$OBJ/MetricKit.o" "${FOUND[@]}"

"${CC[@]}" -c "$PROVIDERS/libcurl.c" -o "$OBJ/libcurl.o"
"${LD[@]}" -dylib -install_name /usr/lib/libcurl.4.dylib -compatibility_version 7.0.0 -current_version 9.0.0     "$OBJ/libcurl.o" "$SYS" -o "$OUT/libcurl.4.dylib"
printf '%s	%s	
' "libcurl.4.dylib" "/usr/lib/libcurl.4.dylib" >> "$MANIFEST_TSV"

"${CC[@]}" -c "$PROVIDERS/Kerberos.c" -o "$OBJ/Kerberos.o"
link_dylib Kerberos /System/Library/Frameworks/Kerberos.framework/Versions/A/Kerberos "$OBJ/Kerberos.o" "$SYS"

"${CC[@]}" -c "$PROVIDERS/NetFS.c" -o "$OBJ/NetFS.o"
link_dylib NetFS /System/Library/Frameworks/NetFS.framework/Versions/A/NetFS "$OBJ/NetFS.o" "$SYS"

# Standalone Swift frameworks / weak Swift overlay dylibs
for fw in CoreTransferable _StoreKit_SwiftUI; do
    "${CC[@]}" -c "$PROVIDERS/swift_gen/$fw.s" -o "$OBJ/$fw.o"
    link_dylib "$fw" "/System/Library/Frameworks/$fw.framework/Versions/A/$fw" "$OBJ/$fw.o" "$SYS"
done

for sw in libswiftCallKit libswiftCoreLocation libswiftIntents libswiftMapKit libswiftSpatial; do
    "${CC[@]}" -c "$PROVIDERS/swift_gen/$sw.s" -o "$OBJ/$sw.o"
    link_dylib "$sw.dylib" "/usr/lib/swift/$sw.dylib" "$OBJ/$sw.o" "$SYS"
done

# 3. Companion dylibs + LC_REEXPORT_DYLIB on existing PureDarwin SDK libraries

# libSystem.B.dylib (18 real POSIX/Mach/fenv/bsearch_b symbols)
"${CC[@]}" -c "$PROVIDERS/libOMW_System.c" -o "$OBJ/libOMW_System.o"
link_dylib libOMW_System.dylib /usr/lib/libOMW_System.dylib "$OBJ/libOMW_System.o" "$SYS"
reexport_sdk libSystem.B.dylib /usr/lib/libSystem.B.dylib /usr/lib/libOMW_System.dylib

# Accelerate (12 real vImage/vU256/cblas symbols)
"${CC[@]}" -c "$PROVIDERS/libOMW_Accelerate.c" -o "$OBJ/libOMW_Accelerate.o"
link_dylib libOMW_Accelerate.dylib /usr/lib/libOMW_Accelerate.dylib "$OBJ/libOMW_Accelerate.o" "$SYS" "$CG"
reexport_sdk Accelerate /System/Library/Frameworks/Accelerate.framework/Versions/A/Accelerate /usr/lib/libOMW_Accelerate.dylib

# AppKit (1 real C + 9 ObjC + 34 Swift symbols)
"${CC[@]}" -c "$PROVIDERS/libOMW_AppKit.m" -o "$OBJ/libOMW_AppKit.o"
"${CC[@]}" -c "$PROVIDERS/swift_gen/AppKit_swift.s" -o "$OBJ/AppKit_swift.o"
link_dylib libOMW_AppKit.dylib /usr/lib/libOMW_AppKit.dylib "$OBJ/libOMW_AppKit.o" "$OBJ/AppKit_swift.o" "${FOUND[@]}" "$APPKIT" "$CG"
reexport_sdk AppKit /System/Library/Frameworks/AppKit.framework/Versions/C/AppKit /usr/lib/libOMW_AppKit.dylib

# CoreGraphics
"${CC[@]}" -c "$PROVIDERS/libOMW_CoreGraphics.c" -o "$OBJ/libOMW_CoreGraphics.o"
link_dylib libOMW_CoreGraphics.dylib /usr/lib/libOMW_CoreGraphics.dylib "$OBJ/libOMW_CoreGraphics.o" "$SYS" "$CG"
reexport_sdk CoreGraphics /System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics /usr/lib/libOMW_CoreGraphics.dylib

# CFNetwork
"${CC[@]}" -c "$PROVIDERS/libOMW_CFNetwork.c" -o "$OBJ/libOMW_CFNetwork.o"
link_dylib libOMW_CFNetwork.dylib /usr/lib/libOMW_CFNetwork.dylib "$OBJ/libOMW_CFNetwork.o" "$SYS" "$CF"
reexport_sdk CFNetwork /System/Library/Frameworks/CFNetwork.framework/Versions/A/CFNetwork /usr/lib/libOMW_CFNetwork.dylib

# ImageIO
"${CC[@]}" -c "$PROVIDERS/libOMW_ImageIO.c" -o "$OBJ/libOMW_ImageIO.o"
link_dylib libOMW_ImageIO.dylib /usr/lib/libOMW_ImageIO.dylib "$OBJ/libOMW_ImageIO.o" "$SYS" "$CF" "$IMAGEIO"
reexport_sdk ImageIO /System/Library/Frameworks/ImageIO.framework/Versions/A/ImageIO /usr/lib/libOMW_ImageIO.dylib

# MetalPerformanceShaders
"${CC[@]}" -c "$PROVIDERS/libOMW_MPS.m" -o "$OBJ/libOMW_MPS.o"
link_dylib libOMW_MPS.dylib /usr/lib/libOMW_MPS.dylib "$OBJ/libOMW_MPS.o" "${FOUND[@]}"
reexport_sdk MetalPerformanceShaders /System/Library/Frameworks/MetalPerformanceShaders.framework/Versions/A/MetalPerformanceShaders /usr/lib/libOMW_MPS.dylib

# WebKit
"${CC[@]}" -c "$PROVIDERS/libOMW_WebKit.m" -o "$OBJ/libOMW_WebKit.o"
link_dylib libOMW_WebKit.dylib /usr/lib/libOMW_WebKit.dylib "$OBJ/libOMW_WebKit.o" "${FOUND[@]}"
reexport_sdk WebKit /System/Library/Frameworks/WebKit.framework/Versions/A/WebKit /usr/lib/libOMW_WebKit.dylib

# CoreServices
"${CC[@]}" -c "$PROVIDERS/libOMW_CoreServices.c" -o "$OBJ/libOMW_CoreServices.o"
link_dylib libOMW_CoreServices.dylib /usr/lib/libOMW_CoreServices.dylib "$OBJ/libOMW_CoreServices.o" "$SYS"
reexport_sdk CoreServices /System/Library/Frameworks/CoreServices.framework/Versions/A/CoreServices /usr/lib/libOMW_CoreServices.dylib

# OpenGL
"${CC[@]}" -c "$PROVIDERS/libOMW_OpenGL.c" -o "$OBJ/libOMW_OpenGL.o"
link_dylib libOMW_OpenGL.dylib /usr/lib/libOMW_OpenGL.dylib "$OBJ/libOMW_OpenGL.o" "$SYS"
reexport_sdk OpenGL /System/Library/Frameworks/OpenGL.framework/Versions/A/OpenGL /usr/lib/libOMW_OpenGL.dylib

# ApplicationServices (non-startup print APIs)
"${CC[@]}" -c "$PROVIDERS/libOMW_AppServices.c" -o "$OBJ/libOMW_AppServices.o"
link_dylib libOMW_AppServices.dylib /usr/lib/libOMW_AppServices.dylib "$OBJ/libOMW_AppServices.o" "$SYS" "$CF"
reexport_sdk ApplicationServices /System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices /usr/lib/libOMW_AppServices.dylib

# PDFKit (non-startup PDFView)
"${CC[@]}" -c "$PROVIDERS/libOMW_PDFKit.m" -o "$OBJ/libOMW_PDFKit.o"
link_dylib libOMW_PDFKit.dylib /usr/lib/libOMW_PDFKit.dylib "$OBJ/libOMW_PDFKit.o" "${FOUND[@]}" "$APPKIT"
reexport_sdk PDFKit /System/Library/Frameworks/PDFKit.framework/Versions/A/PDFKit /usr/lib/libOMW_PDFKit.dylib

# SecurityInterface (keep short companion name to fit 80B header space!)
"${CC[@]}" -c "$PROVIDERS/libOMW_SecurityInterface.m" -o "$OBJ/libOMW_SecIf.o"
link_dylib libOMW_SecIf.dylib /usr/lib/libOMW_SecIf.dylib "$OBJ/libOMW_SecIf.o" "${FOUND[@]}"
reexport_sdk SecurityInterface /System/Library/Frameworks/SecurityInterface.framework/Versions/A/SecurityInterface /usr/lib/libOMW_SecIf.dylib

# CoreML (real MLDictionaryFeatureProvider)
"${CC[@]}" -c "$PROVIDERS/libOMW_CoreML.m" -o "$OBJ/libOMW_CoreML.o"
link_dylib libOMW_CoreML.dylib /usr/lib/libOMW_CoreML.dylib "$OBJ/libOMW_CoreML.o" "${FOUND[@]}"
reexport_sdk CoreML /System/Library/Frameworks/CoreML.framework/Versions/A/CoreML /usr/lib/libOMW_CoreML.dylib

# Swift companion re-exports
"${CC[@]}" -c "$PROVIDERS/swift_gen/libswiftCoreGraphics_real.c" -o "$OBJ/libswiftCG_real.o"
"${CC[@]}" -c "$PROVIDERS/swift_gen/libswiftCoreGraphics_swift.s" -o "$OBJ/libswiftCG_swift.o"
link_dylib libOMW_SwiftCG.dylib /usr/lib/libOMW_SwiftCG.dylib "$OBJ/libswiftCG_real.o" "$OBJ/libswiftCG_swift.o" "$SYS" "$CG"
reexport_sdk libswiftCoreGraphics.dylib /usr/lib/swift/libswiftCoreGraphics.dylib /usr/lib/libOMW_SwiftCG.dylib

declare -A SWIFT_TARGETS=(
    [SwiftUI]="/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI:SwiftUI_swift:libOMW_SwiftUI.dylib"
    [Accessibility]="/System/Library/Frameworks/Accessibility.framework/Versions/A/Accessibility:Accessibility_swift:libOMW_A11y.dylib"
    [Foundation]="/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation:Foundation_swift:libOMW_Found.dylib"
    [StoreKit]="/System/Library/Frameworks/StoreKit.framework/Versions/A/StoreKit:StoreKit_swift:libOMW_StoreKit.dylib"
    [AppIntents]="/System/Library/Frameworks/AppIntents.framework/Versions/A/AppIntents:AppIntents_swift:libOMW_AppInt.dylib"
    [WidgetKit]="/System/Library/Frameworks/WidgetKit.framework/Versions/A/WidgetKit:WidgetKit_swift:libOMW_WidgetKit.dylib"
    [libswiftQuartzCore.dylib]="/usr/lib/swift/libswiftQuartzCore.dylib:libswiftQuartzCore_swift:libOMW_SwiftQC.dylib"
    [libswiftUniformTypeIdentifiers.dylib]="/usr/lib/swift/libswiftUniformTypeIdentifiers.dylib:libswiftUTType_swift:libOMW_SwiftUT.dylib"
)

for out_name in "${!SWIFT_TARGETS[@]}"; do
    IFS=':' read -r target asm_name comp_name <<< "${SWIFT_TARGETS[$out_name]}"
    "${CC[@]}" -c "$PROVIDERS/swift_gen/$asm_name.s" -o "$OBJ/$asm_name.o"
    link_dylib "$comp_name" "/usr/lib/$comp_name" "$OBJ/$asm_name.o" "$SYS"
    reexport_sdk "$out_name" "$target" "/usr/lib/$comp_name"
done

# 4. Generate manifest-fragment.json in OpenMac 0.13 format
python3 - "$OUT" "$MANIFEST_TSV" "$ROOT/manifest-fragment.json" <<'PY'
import hashlib, json, sys
from pathlib import Path

out_dir = Path(sys.argv[1])
tsv = Path(sys.argv[2]).read_text().splitlines()
manifest_path = Path(sys.argv[3])

files = []
seen = set()
for line in tsv:
    if not line.strip():
        continue
    parts = line.split("\t")
    fname, target = parts[0], parts[1]
    prev = parts[2] if len(parts) > 2 and parts[2] else None
    if target in seen:
        continue
    seen.add(target)
    p = out_dir / fname
    sha = hashlib.sha256(p.read_bytes()).hexdigest()
    entry = {"file": fname, "target": target, "sha256": sha}
    if prev:
        entry["previous"] = prev
    files.append(entry)

manifest = {"format": 1, "files": files}
manifest_path.write_text(json.dumps(manifest, indent=2) + "\n")
print(f"Wrote {manifest_path} with {len(files)} entries.")
PY

echo "=== ALL WORD PROVIDERS BUILT SUCCESSFULLY ==="
