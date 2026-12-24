#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Paths default to this checkout; override with OPENMAC_SDK / OPENMAC_REPO / OPENMAC_WORK.
# Sources live next to this script in the repository (parallel-ghostty/ in the original work tree).
ROOT="${OPENMAC_GHOSTTY_DIR:-$HERE}"
if [ -d "$ROOT/providers" ]; then PROV="$ROOT/providers"; else PROV="$ROOT"; fi
FIX="$ROOT/fixtures"
OUT="$ROOT/out"
OBJ="$ROOT/work/obj"
SDK="${OPENMAC_SDK:-${OPENMAC_WORK:-/workspace/openmacos-work}/sdk}"
OPENMAC_REPO="${OPENMAC_REPO:-$(cd "$HERE/../../../.." && pwd)}"
AVAIL="$OPENMAC_REPO/compatibility/0.9/Source/Sources/availability-compat.h"
CLANG="clang-19"
LD64="ld64.lld-19"

mkdir -p "$OUT" "$OBJ"
python3 "$PROV/gen_swift_shims.py"

COMPILE=("$CLANG" -target x86_64-apple-macos26.5 -O2 -fPIC -fblocks -isystem "$SDK/usr/include" -F "$SDK/System/Library/Frameworks" -include "$AVAIL" -Wno-nullability-completeness -Wno-deprecated-declarations -Wno-literal-range -D__DARWIN_ONLY_UNIX_CONFORMANCE=1 -D_DARWIN_C_SOURCE)
LINK=("$LD64" -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -headerpad 0x100 -syslibroot "$SDK")

SYS="$SDK/usr/lib/libSystem.B.dylib"
OBJC="$SDK/usr/lib/libobjc.A.dylib"
SWCORE="$SDK/usr/lib/swift/libswiftCore.dylib"
CF="$SDK/System/Library/Frameworks/CoreFoundation.framework/Versions/A/CoreFoundation"
FND="$SDK/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation"
CG="$SDK/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics"
APPKIT="$SDK/System/Library/Frameworks/AppKit.framework/Versions/A/AppKit"

"${COMPILE[@]}" -c "$PROV/GhosttyAppKitCompat.m" -o "$OBJ/GhosttyAppKitCompat.o"
"${LINK[@]}" -dylib -install_name /usr/lib/libOpenMacGhosttyAppKit.dylib -compatibility_version 1 -current_version 1 "$OBJ/GhosttyAppKitCompat.o" "$SYS" "$OBJC" "$CF" "$FND" "$CG" -o "$OUT/libOpenMacGhosttyAppKit.dylib"

"${COMPILE[@]}" -c "$PROV/GhosttyFoundationCompat.m" -o "$OBJ/GhosttyFoundationCompat.o"
"${COMPILE[@]}" -c "$PROV/GhosttyFoundationReal.c" -o "$OBJ/GhosttyFoundationReal.o"
"$CLANG" -target x86_64-apple-macos26.5 -c "$PROV/GhosttyFoundationSwiftShims.s" -o "$OBJ/GhosttyFoundationSwiftShims.o"
"${LINK[@]}" -dylib -install_name /usr/lib/libOpenMacGhosttyFoundation.dylib -compatibility_version 1 -current_version 1 "$OBJ/GhosttyFoundationCompat.o" "$OBJ/GhosttyFoundationReal.o" "$OBJ/GhosttyFoundationSwiftShims.o" "$SYS" "$OBJC" "$SWCORE" "$CF" "$FND" -o "$OUT/libOpenMacGhosttyFoundation.dylib"

"${COMPILE[@]}" -c "$PROV/GhosttyGraphicsCompat.c" -o "$OBJ/GhosttyGraphicsCompat.o"
"${LINK[@]}" -dylib -install_name /usr/lib/libOpenMacGhosttyGraphics.dylib -compatibility_version 1 -current_version 1 "$OBJ/GhosttyGraphicsCompat.o" "$SYS" "$CF" "$CG" -o "$OUT/libOpenMacGhosttyGraphics.dylib"

"${COMPILE[@]}" -c "$PROV/GhosttySwiftOverlays.m" -o "$OBJ/GhosttySwiftOverlays.o"
"${LINK[@]}" -dylib -install_name /usr/lib/libOpenMacGhosttySwiftOverlays.dylib -compatibility_version 1 -current_version 1 "$OBJ/GhosttySwiftOverlays.o" "$SYS" "$OBJC" "$CF" "$CG" "$APPKIT" -o "$OUT/libOpenMacGhosttySwiftOverlays.dylib"

"$CLANG" -target x86_64-apple-macos26.5 -c "$PROV/CoreTransferableShims.s" -o "$OBJ/CoreTransferableShims.o"
"${LINK[@]}" -dylib -install_name /System/Library/Frameworks/CoreTransferable.framework/Versions/A/CoreTransferable -compatibility_version 1 -current_version 1 "$OBJ/CoreTransferableShims.o" "$SYS" -o "$OUT/CoreTransferable"

"$CLANG" -target x86_64-apple-macos26.5 -c "$PROV/GhosttyAppIntentsShims.s" -o "$OBJ/GhosttyAppIntentsShims.o"
"${LINK[@]}" -dylib -install_name /usr/lib/libOpenMacGhosttyAppIntents.dylib -compatibility_version 1 -current_version 1 "$OBJ/GhosttyAppIntentsShims.o" "$SYS" -o "$OUT/libOpenMacGhosttyAppIntents.dylib"

"${COMPILE[@]}" -c "$PROV/GhosttySwiftUIReal.c" -o "$OBJ/GhosttySwiftUIReal.o"
"$CLANG" -target x86_64-apple-macos26.5 -c "$PROV/GhosttySwiftUIShims.s" -o "$OBJ/GhosttySwiftUIShims.o"
"${LINK[@]}" -dylib -install_name /usr/lib/libOpenMacGhosttySwiftUI.dylib -undefined dynamic_lookup -compatibility_version 1 -current_version 1 "$OBJ/GhosttySwiftUIShims.o" "$OBJ/GhosttySwiftUIReal.o" "$SYS" "$SWCORE" -o "$OUT/libOpenMacGhosttySwiftUI.dylib"

"${COMPILE[@]}" -c "$PROV/SessionLogin.c" -o "$OBJ/SessionLogin.o"
"${LINK[@]}" "$OBJ/SessionLogin.o" "$SYS" -o "$OUT/login"

# ExitTrace.c is committed next to this script; only refresh it from 0.11 when that copy exists.
if [ -f "$OPENMAC_REPO/compatibility/0.11/ghostty/ExitTrace.c" ] && [ ! -f "$PROV/ExitTrace.c" ]; then
  cp "$OPENMAC_REPO/compatibility/0.11/ghostty/ExitTrace.c" "$PROV/ExitTrace.c"
fi
"${COMPILE[@]}" -c "$PROV/ExitTrace.c" -o "$OBJ/ExitTrace.o" || true
if [ -f "$OBJ/ExitTrace.o" ]; then
  "${LINK[@]}" -dylib -install_name /opt/openmac-compat/diagnostics/ghostty-exit-trace.dylib -compatibility_version 1 -current_version 1 "$OBJ/ExitTrace.o" "$SYS" -o "$OUT/ghostty-exit-trace.dylib"
fi

"${COMPILE[@]}" -c "$FIX/GhosttyTabWindowFixture.m" -o "$OBJ/GhosttyTabWindowFixture.o"
"${LINK[@]}" "$OBJ/GhosttyTabWindowFixture.o" "$SYS" "$OBJC" "$CF" "$FND" "$CG" "$APPKIT" "$OUT/libOpenMacGhosttyAppKit.dylib" "$OUT/libOpenMacGhosttyFoundation.dylib" "$OUT/libOpenMacGhosttyGraphics.dylib" "$OUT/libOpenMacGhosttySwiftOverlays.dylib" -o "$OUT/ghostty-tab-window-fixture"

echo "=== BUILD COMPLETE ==="
ls -lh "$OUT"
