#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SDK="${OPENMAC_SDK:-${OPENMAC_WORK:-/workspace/openmacos-work}/sdk}"
OUT="$HERE/out"
mkdir -p "$OUT"

CC="clang-19"
LD="ld64.lld-19"
FRAMEWORKS="$SDK/System/Library/Frameworks"

"$CC" -target x86_64-apple-macos26.5 -O2 -fPIC -fobjc-arc \
  -isystem "$SDK/usr/include" -F "$FRAMEWORKS" \
  -c "$HERE/OpenMacLiquidGlass.m" -o "$OUT/OpenMacLiquidGlass.o"

"$LD" -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -syslibroot "$SDK" \
  -dylib -install_name /usr/lib/libOpenMacLiquidGlass.dylib \
  -compatibility_version 1 -current_version 1 \
  "$OUT/OpenMacLiquidGlass.o" \
  "$SDK/usr/lib/libSystem.B.dylib" \
  "$SDK/usr/lib/libobjc.A.dylib" \
  "$SDK/usr/lib/libFoundation.dylib" \
  "$FRAMEWORKS/AppKit.framework/Versions/A/AppKit" \
  -o "$OUT/libOpenMacLiquidGlass.dylib"

echo "built $OUT/libOpenMacLiquidGlass.dylib"
