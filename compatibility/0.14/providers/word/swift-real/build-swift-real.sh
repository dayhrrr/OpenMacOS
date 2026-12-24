#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Paths default to this checkout; override with OPENMAC_SDK / OPENMAC_REPO / OPENMAC_WORK.
BASE="$HERE"
ROOT="$(dirname "$HERE")"
# Swift 6.3.3 toolchain + Darwin resource dir are NOT in the repo; point SWIFT_TOOLCHAIN_DIR at your install.
TOOLCHAIN="${SWIFT_TOOLCHAIN_DIR:-$BASE/toolchain}"
SW="${SWIFT_FRONTEND:-$TOOLCHAIN/swift-6.3.3-RELEASE-debian12/usr/bin/swift-frontend}"
RES="${SWIFT_DARWIN_RESOURCES:-$TOOLCHAIN/darwin-resources}"
if [ -d "$ROOT/providers" ]; then C_PROV="$ROOT/providers"; else C_PROV="$ROOT"; fi
SDK="${OPENMAC_SDK:-${OPENMAC_WORK:-/workspace/openmacos-work}/sdk}"
OPENMAC_REPO="${OPENMAC_REPO:-$(cd "$HERE/../../../../.." && pwd)}"
AVAIL="$OPENMAC_REPO/compatibility/0.9/Source/Sources/availability-compat.h"
APPEND="$OPENMAC_REPO/compatibility/0.9/Source/Sources/append-reexport.py"
SRC="$BASE/src"
MOD="$BASE/modules"
OBJ="$BASE/obj"
OUT="$BASE/out/payload"
mkdir -p "$MOD" "$OBJ/clang-cache" "$OUT"

FW="$SDK/System/Library/Frameworks"
SYS="$SDK/usr/lib/libSystem.B.dylib"
OBJC="$SDK/usr/lib/libobjc.A.dylib"
CF="$SDK/usr/lib/libCoreFoundation.dylib"
FOUND_LIB="$SDK/usr/lib/libFoundation.dylib"
FOUND_FW="$FW/Foundation.framework/Versions/C/Foundation"
FOUND=("$SYS" "$OBJC" "$FOUND_LIB")
CG="$FW/CoreGraphics.framework/Versions/A/CoreGraphics"
APPKIT="$FW/AppKit.framework/Versions/C/AppKit"
IMAGEIO="$FW/ImageIO.framework/Versions/A/ImageIO"
SWC="$SDK/usr/lib/swift/libswiftCore.dylib"
SWF="$SDK/usr/lib/swift/libswiftFoundation.dylib"
FE="$SDK/usr/lib/swift/libFoundationEssentials.dylib"
CONC="$SDK/usr/lib/swift/libswift_Concurrency.dylib"
SWCF="$SDK/usr/lib/swift/libswiftCoreFoundation.dylib"
SWCG="$SDK/usr/lib/swift/libswiftCoreGraphics.dylib"
UT="$SDK/usr/lib/swift/libswiftUniformTypeIdentifiers.dylib"
SUI="$FW/SwiftUI.framework/Versions/A/SwiftUI"
SK="$FW/StoreKit.framework/Versions/A/StoreKit"
COMB="$FW/Combine.framework/Versions/A/Combine"
AI="$FW/AppIntents.framework/Versions/A/AppIntents"

SWFLAGS=(-target x86_64-apple-macos14.0 -sdk "$SDK" -resource-dir "$RES"
         -module-cache-path "$OBJ/clang-cache" -enable-library-evolution -O -parse-as-library
         -I "$MOD" -import-objc-header "$SRC/bridge.h"
         -Xcc -I -Xcc "$SDK/usr/include" -Xcc -F -Xcc "$FW"
         -Xcc -isystem -Xcc "$(clang-19 -print-resource-dir)/include")

CC=(clang-19 -target x86_64-apple-macos26.5 -O2 -fPIC -fblocks
    -isystem "$SDK/usr/include" -F "$FW" -include "$AVAIL"
    -D_DARWIN_C_SOURCE -D__DARWIN_ONLY_UNIX_CONFORMANCE=1
    -Wno-nullability-completeness -Wno-literal-range -Wno-deprecated-declarations -Wno-swift-name-attribute)

LD=(ld64.lld-19 -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -syslibroot "$SDK")

MANIFEST_TSV="$OBJ/manifest-swift-real.tsv"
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
 if cmd==0xd: o=struct.unpack_from("<I",d,c+8)[0]; print(d[c+o:c+l].split(b"\x00",1)[0].decode()); break
 c+=l' "$src")
    python3 "$APPEND" "$src" "$OUT/$out_file" "$sha" "$ident" "$companion_install"
    printf '%s	%s	%s
' "$out_file" "$sdk_target" "$sha" >> "$MANIFEST_TSV"
}

# 1. Copy real cross-compiled SQLite 3.47.2 & libxml2 2.13.5
cp -f "$ROOT/out/libsqlite3.dylib" "$OUT/libsqlite3.dylib"
printf '%s	%s	
' "libsqlite3.dylib" "/usr/lib/libsqlite3.dylib" >> "$MANIFEST_TSV"
cp -f "$ROOT/out/libxml2.2.dylib" "$OUT/libxml2.2.dylib"
printf '%s	%s	
' "libxml2.2.dylib" "/usr/lib/libxml2.2.dylib" >> "$MANIFEST_TSV"

# 2. Emit compile-time interface .swiftmodules (used only during swift-frontend compilation)
"$SW" -emit-module -emit-module-path "$MOD/CoreGraphics.swiftmodule" "${SWFLAGS[@]}" -module-name CoreGraphics "$SRC/mod_CoreGraphics.swift"
"$SW" -emit-module -emit-module-path "$MOD/Foundation.swiftmodule" "${SWFLAGS[@]}" -module-name Foundation "$SRC/mod_Foundation.swift"
"$SW" -emit-module -emit-module-path "$MOD/Combine.swiftmodule" "${SWFLAGS[@]}" -module-name Combine "$SRC/mod_Combine.swift"
"$SW" -emit-module -emit-module-path "$MOD/StoreKit.swiftmodule" "${SWFLAGS[@]}" -module-name StoreKit "$SRC/mod_StoreKit.swift"
"$SW" -emit-module -emit-module-path "$MOD/UniformTypeIdentifiers.swiftmodule" "${SWFLAGS[@]}" -module-name UniformTypeIdentifiers "$SRC/mod_UTType.swift"
"$SW" -emit-module -emit-module-path "$MOD/CoreTransferable.swiftmodule" "${SWFLAGS[@]}" -module-name CoreTransferable "$SRC/CoreTransferable.swift"
"$SW" -emit-module -emit-module-path "$MOD/SwiftUI.swiftmodule" "${SWFLAGS[@]}" -module-name SwiftUI "$SRC/mod_SwiftUI2.swift" "$SRC/SwiftUI_real.swift"

# 3. Standalone missing libraries & enhanced MetricKit
"${CC[@]}" -c "$C_PROV/MetricKit.m" -o "$OBJ/MetricKit.o"
link_dylib MetricKit /System/Library/Frameworks/MetricKit.framework/Versions/A/MetricKit "$OBJ/MetricKit.o" "${FOUND[@]}"

"${CC[@]}" -c "$C_PROV/libcurl.c" -o "$OBJ/libcurl.o"
"${LD[@]}" -dylib -install_name /usr/lib/libcurl.4.dylib -compatibility_version 7.0.0 -current_version 9.0.0     "$OBJ/libcurl.o" "$SYS" -o "$OUT/libcurl.4.dylib"
printf '%s	%s	
' "libcurl.4.dylib" "/usr/lib/libcurl.4.dylib" >> "$MANIFEST_TSV"

"${CC[@]}" -c "$C_PROV/Kerberos.c" -o "$OBJ/Kerberos.o"
link_dylib Kerberos /System/Library/Frameworks/Kerberos.framework/Versions/A/Kerberos "$OBJ/Kerberos.o" "$SYS"

"${CC[@]}" -c "$C_PROV/NetFS.c" -o "$OBJ/NetFS.o"
link_dylib NetFS /System/Library/Frameworks/NetFS.framework/Versions/A/NetFS "$OBJ/NetFS.o" "$SYS"

# Real Swift 6.3.3 standalone frameworks: CoreTransferable & _StoreKit_SwiftUI
"$SW" -emit-object "${SWFLAGS[@]}" -module-name CoreTransferable "$SRC/CoreTransferable.swift" -o "$OBJ/CoreTransferable.o"
link_dylib CoreTransferable /System/Library/Frameworks/CoreTransferable.framework/Versions/A/CoreTransferable \
    "$OBJ/CoreTransferable.o" "$SYS" "$OBJC" "$SWC" "$SWF" "$FE" "$CONC" "$UT" "$FOUND_FW"
"$SW" -emit-object "${SWFLAGS[@]}" -module-name _StoreKit_SwiftUI "$SRC/_StoreKit_SwiftUI_real.swift" -o "$OBJ/_StoreKit_SwiftUI_real.o"
link_dylib _StoreKit_SwiftUI /System/Library/Frameworks/_StoreKit_SwiftUI.framework/Versions/A/_StoreKit_SwiftUI     "$OBJ/_StoreKit_SwiftUI_real.o" "$SYS" "$SWC" "$SUI" "$SK"

# Weak Swift overlay force-load libraries (real 8-byte __swift_FORCE_LOAD_$_swift* markers)
for pair in "CallKit:libswiftCallKit" "CoreLocation:libswiftCoreLocation" "Intents:libswiftIntents" "MapKit:libswiftMapKit" "Spatial:libswiftSpatial"; do
    IFS=':' read -r short dylib <<< "$pair"
    "${CC[@]}" -c "$SRC/fl_$short.c" -o "$OBJ/fl_$short.o"
    link_dylib "$dylib.dylib" "/usr/lib/swift/$dylib.dylib" "$OBJ/fl_$short.o" "$SYS"
done

# 4. C/ObjC companion dylibs + LC_REEXPORT_DYLIB
"${CC[@]}" -c "$C_PROV/libOMW_System.c" -o "$OBJ/libOMW_System.o"
link_dylib libOMW_System.dylib /usr/lib/libOMW_System.dylib "$OBJ/libOMW_System.o" "$SYS"
reexport_sdk libSystem.B.dylib /usr/lib/libSystem.B.dylib /usr/lib/libOMW_System.dylib

"${CC[@]}" -c "$C_PROV/libOMW_Accelerate.c" -o "$OBJ/libOMW_Accelerate.o"
link_dylib libOMW_Accelerate.dylib /usr/lib/libOMW_Accelerate.dylib "$OBJ/libOMW_Accelerate.o" "$SYS" "$CG"
reexport_sdk Accelerate /System/Library/Frameworks/Accelerate.framework/Versions/A/Accelerate /usr/lib/libOMW_Accelerate.dylib

# AppKit: REAL Swift 6.3.3 AttributeScopes ONLY (34/34 exact match; 6 ObjC classes + NSDrawNinePartImage come from libOpenMacSharedAppKit.dylib without duplicates!)
"$SW" -emit-object "${SWFLAGS[@]}" -module-name AppKit "$SRC/AppKit_real.swift" -o "$OBJ/AppKit_real.o"
link_dylib libOMW_AppKit.dylib /usr/lib/libOMW_AppKit.dylib "$OBJ/AppKit_real.o" \
    "${FOUND[@]}" "$APPKIT" "$CG" "$SWC" "$SWF" "$FE" "$FOUND_FW"
reexport_sdk AppKit /System/Library/Frameworks/AppKit.framework/Versions/C/AppKit /usr/lib/libOMW_AppKit.dylib

"${CC[@]}" -c "$C_PROV/libOMW_CoreGraphics.c" -o "$OBJ/libOMW_CoreGraphics.o"
link_dylib libOMW_CoreGraphics.dylib /usr/lib/libOMW_CoreGraphics.dylib "$OBJ/libOMW_CoreGraphics.o" "$SYS" "$CG"
reexport_sdk CoreGraphics /System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics /usr/lib/libOMW_CoreGraphics.dylib

"${CC[@]}" -c "$C_PROV/libOMW_CFNetwork.c" -o "$OBJ/libOMW_CFNetwork.o"
link_dylib libOMW_CFNetwork.dylib /usr/lib/libOMW_CFNetwork.dylib "$OBJ/libOMW_CFNetwork.o" "$SYS" "$CF"
reexport_sdk CFNetwork /System/Library/Frameworks/CFNetwork.framework/Versions/A/CFNetwork /usr/lib/libOMW_CFNetwork.dylib

"${CC[@]}" -c "$C_PROV/libOMW_ImageIO.c" -o "$OBJ/libOMW_ImageIO.o"
link_dylib libOMW_ImageIO.dylib /usr/lib/libOMW_ImageIO.dylib "$OBJ/libOMW_ImageIO.o" "$SYS" "$CF" "$IMAGEIO"
reexport_sdk ImageIO /System/Library/Frameworks/ImageIO.framework/Versions/A/ImageIO /usr/lib/libOMW_ImageIO.dylib

"${CC[@]}" -c "$C_PROV/libOMW_MPS.m" -o "$OBJ/libOMW_MPS.o"
link_dylib libOMW_MPS.dylib /usr/lib/libOMW_MPS.dylib "$OBJ/libOMW_MPS.o" "${FOUND[@]}"
reexport_sdk MetalPerformanceShaders /System/Library/Frameworks/MetalPerformanceShaders.framework/Versions/A/MetalPerformanceShaders /usr/lib/libOMW_MPS.dylib

"${CC[@]}" -c "$C_PROV/libOMW_WebKit.m" -o "$OBJ/libOMW_WebKit.o"
link_dylib libOMW_WebKit.dylib /usr/lib/libOMW_WebKit.dylib "$OBJ/libOMW_WebKit.o" "${FOUND[@]}"
reexport_sdk WebKit /System/Library/Frameworks/WebKit.framework/Versions/A/WebKit /usr/lib/libOMW_WebKit.dylib

"${CC[@]}" -c "$C_PROV/libOMW_CoreServices.c" -o "$OBJ/libOMW_CoreServices.o"
link_dylib libOMW_CoreServices.dylib /usr/lib/libOMW_CoreServices.dylib "$OBJ/libOMW_CoreServices.o" "$SYS"
reexport_sdk CoreServices /System/Library/Frameworks/CoreServices.framework/Versions/A/CoreServices /usr/lib/libOMW_CoreServices.dylib

"${CC[@]}" -c "$C_PROV/libOMW_OpenGL.c" -o "$OBJ/libOMW_OpenGL.o"
link_dylib libOMW_OpenGL.dylib /usr/lib/libOMW_OpenGL.dylib "$OBJ/libOMW_OpenGL.o" "$SYS"
reexport_sdk OpenGL /System/Library/Frameworks/OpenGL.framework/Versions/A/OpenGL /usr/lib/libOMW_OpenGL.dylib

"${CC[@]}" -c "$C_PROV/libOMW_AppServices.c" -o "$OBJ/libOMW_AppServices.o"
link_dylib libOMW_AppServices.dylib /usr/lib/libOMW_AppServices.dylib "$OBJ/libOMW_AppServices.o" "$SYS" "$CF"
reexport_sdk ApplicationServices /System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices /usr/lib/libOMW_AppServices.dylib

"${CC[@]}" -c "$C_PROV/libOMW_PDFKit.m" -o "$OBJ/libOMW_PDFKit.o"
link_dylib libOMW_PDFKit.dylib /usr/lib/libOMW_PDFKit.dylib "$OBJ/libOMW_PDFKit.o" "${FOUND[@]}" "$APPKIT"
reexport_sdk PDFKit /System/Library/Frameworks/PDFKit.framework/Versions/A/PDFKit /usr/lib/libOMW_PDFKit.dylib

# SecurityInterface: deduplicated — PureDarwin 2026.12 SDK SecurityInterface already exports SFCertificateTrustPanel & SFChooseIdentityPanel
rm -f "$OUT/libOMW_SecIf.dylib" "$OUT/SecurityInterface"

"${CC[@]}" -c "$C_PROV/libOMW_CoreML.m" -o "$OBJ/libOMW_CoreML.o"
link_dylib libOMW_CoreML.dylib /usr/lib/libOMW_CoreML.dylib "$OBJ/libOMW_CoreML.o" "${FOUND[@]}"
reexport_sdk CoreML /System/Library/Frameworks/CoreML.framework/Versions/A/CoreML /usr/lib/libOMW_CoreML.dylib

# 5. REAL Swift 6.3.3 Companion Re-exports!

# Accessibility (14/14 real Swift 6.3.3)
"$SW" -emit-object "${SWFLAGS[@]}" -module-name Accessibility "$SRC/Accessibility_real.swift" -o "$OBJ/Accessibility_real.o"
link_dylib libOMW_A11y.dylib /usr/lib/libOMW_A11y.dylib "$OBJ/Accessibility_real.o" "$SYS" "$SWC" "$SWF" "$FE" "$FOUND_FW"
reexport_sdk Accessibility /System/Library/Frameworks/Accessibility.framework/Versions/A/Accessibility /usr/lib/libOMW_A11y.dylib

# Foundation (4/4 real Swift 6.3.3)
"$SW" -emit-object "${SWFLAGS[@]}" -module-name Foundation -primary-file "$SRC/Foundation_real.swift" "$SRC/mod_Foundation.swift" -o "$OBJ/Foundation_real.o"
link_dylib libOMW_Found.dylib /usr/lib/libOMW_Found.dylib "$OBJ/Foundation_real.o" "$SYS" "$OBJC" "$SWC" "$SWF" "$FE" "$FOUND_FW"
reexport_sdk Foundation /System/Library/Frameworks/Foundation.framework/Versions/C/Foundation /usr/lib/libOMW_Found.dylib

# StoreKit (2/2 real Swift 6.3.3)
"$SW" -emit-object "${SWFLAGS[@]}" -module-name StoreKit -primary-file "$SRC/StoreKit_real.swift" "$SRC/mod_StoreKit.swift" -o "$OBJ/StoreKit_real.o"
link_dylib libOMW_StoreKit.dylib /usr/lib/libOMW_StoreKit.dylib "$OBJ/StoreKit_real.o" "$SYS" "$SWC" "$SK"
reexport_sdk StoreKit /System/Library/Frameworks/StoreKit.framework/Versions/A/StoreKit /usr/lib/libOMW_StoreKit.dylib

# AppIntents (1/1 real Swift 6.3.3)
"$SW" -emit-object "${SWFLAGS[@]}" -module-name AppIntents -primary-file "$SRC/AppIntents_real.swift" "$SRC/mod_AppIntents.swift" -o "$OBJ/AppIntents_real.o"
link_dylib libOMW_AppInt.dylib /usr/lib/libOMW_AppInt.dylib "$OBJ/AppIntents_real.o" "$SYS" "$SWC" "$SWF" "$FE" "$FOUND_FW" "$AI"
reexport_sdk AppIntents /System/Library/Frameworks/AppIntents.framework/Versions/A/AppIntents /usr/lib/libOMW_AppInt.dylib

# libswiftCoreGraphics (8/8 real Swift 6.3.3 + real C CGColor/CGContext)
"$SW" -emit-object "${SWFLAGS[@]}" -module-name CoreGraphics "$SRC/CoreGraphics_real.swift" -o "$OBJ/CoreGraphics_sw.o"
"${CC[@]}" -c "$SRC/CoreGraphics_real.c" -o "$OBJ/CoreGraphics_c.o"
link_dylib libOMW_SwiftCG.dylib /usr/lib/libOMW_SwiftCG.dylib "$OBJ/CoreGraphics_sw.o" "$OBJ/CoreGraphics_c.o" "$SYS" "$SWC" "$CG"
reexport_sdk libswiftCoreGraphics.dylib /usr/lib/swift/libswiftCoreGraphics.dylib /usr/lib/libOMW_SwiftCG.dylib

# libswiftQuartzCore (1/1 real ObjC CATransform3D._bridgeToObjectiveC)
"${CC[@]}" -c "$SRC/QuartzCore_real.m" -o "$OBJ/QuartzCore_real.o"
link_dylib libOMW_SwiftQC.dylib /usr/lib/libOMW_SwiftQC.dylib "$OBJ/QuartzCore_real.o" "$SYS" "$OBJC" "$FOUND_FW"
reexport_sdk libswiftQuartzCore.dylib /usr/lib/swift/libswiftQuartzCore.dylib /usr/lib/libOMW_SwiftQC.dylib

# libswiftUniformTypeIdentifiers (1/1 real Swift 6.3.3)
"$SW" -emit-object "${SWFLAGS[@]}" -module-name UniformTypeIdentifiers -primary-file "$SRC/UTType_real.swift" "$SRC/mod_UTType.swift" -o "$OBJ/UTType_real.o"
link_dylib libOMW_SwiftUT.dylib /usr/lib/libOMW_SwiftUT.dylib "$OBJ/UTType_real.o" "$SYS" "$SWC" "$UT"
reexport_sdk libswiftUniformTypeIdentifiers.dylib /usr/lib/swift/libswiftUniformTypeIdentifiers.dylib /usr/lib/libOMW_SwiftUT.dylib

# SwiftUI (187/189 real Swift 6.3.3 + 2 weak symbols = 189/189!)
"$SW" -emit-object "${SWFLAGS[@]}" -module-name SwiftUI -primary-file "$SRC/SwiftUI_real.swift" "$SRC/mod_SwiftUI2.swift" -o "$OBJ/SwiftUI_real.o"
"${CC[@]}" -c "$SRC/SwiftUI_weak2.s" -o "$OBJ/SwiftUI_weak2.o"
link_dylib libOMW_SwiftUI.dylib /usr/lib/libOMW_SwiftUI.dylib "$OBJ/SwiftUI_real.o" "$OBJ/SwiftUI_weak2.o"     "$SYS" "$OBJC" "$SWC" "$SWF" "$FE" "$CONC" "$SWCF" "$SWCG" "$UT" "$FOUND_FW" "$SUI" "$COMB" "$OUT/CoreTransferable"
reexport_sdk SwiftUI /System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI /usr/lib/libOMW_SwiftUI.dylib

# WidgetKit (54/54 real Swift 6.3.3!)
"$SW" -emit-object "${SWFLAGS[@]}" -module-name WidgetKit "$SRC/WidgetKit_real.swift" -o "$OBJ/WidgetKit_real.o"
link_dylib libOMW_WidgetKit.dylib /usr/lib/libOMW_WidgetKit.dylib "$OBJ/WidgetKit_real.o"     "$SYS" "$OBJC" "$SWC" "$SWF" "$FE" "$CONC" "$SWCF" "$SWCG" "$FOUND_FW" "$SUI" "$OUT/libOMW_SwiftUI.dylib"
reexport_sdk WidgetKit /System/Library/Frameworks/WidgetKit.framework/Versions/A/WidgetKit /usr/lib/libOMW_WidgetKit.dylib

# 6. Generate manifest-swift-real.json in OpenMac 0.13 format
python3 - "$OUT" "$MANIFEST_TSV" "$BASE/manifest-swift-real.json" <<'PY'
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

echo "=== ALL SWIFT-REAL WORD PROVIDERS BUILT SUCCESSFULLY ==="
