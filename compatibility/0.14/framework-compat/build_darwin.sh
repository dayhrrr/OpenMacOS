#!/usr/bin/env bash
# Cross-compile real framework/companion dylibs for x86_64-apple-macos against PureDarwin SDK.
set -euo pipefail
cd "$(dirname "$0")"
SDK="${OPENMAC_SDK:-/workspace/openmacos-work/sdk}"
REPO="$(cd ../../.. && pwd)"
AVAIL="$REPO/compatibility/0.9/Source/Sources/availability-compat.h"
OUT=build/darwin
OBJ=build/darwin-obj
mkdir -p "$OUT" "$OBJ"

if [[ ! -f "$SDK/usr/lib/libSystem.B.dylib" ]]; then
  echo "OPENMAC_SDK missing libSystem at $SDK" >&2
  exit 2
fi

CC=(clang-19 -target x86_64-apple-macos26.5 -mmacosx-version-min=10.13 -O2 -fPIC -fblocks -fobjc-arc
    -isysroot "$SDK" -I"$SDK/usr/include/libkern" -F "$SDK/System/Library/Frameworks"
    -include "$AVAIL" -D_DARWIN_C_SOURCE -Iinclude
    -Wno-nullability-completeness -Wno-objc-missing-super-calls
    -Wno-incomplete-implementation -Wno-deprecated-declarations)
LD=(ld64.lld-19 -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -syslibroot "$SDK")

CFLAGS_C=(-target x86_64-apple-macos26.5 -mmacosx-version-min=10.13 -O2 -fPIC -fvisibility=hidden
          -isysroot "$SDK" -I"$SDK/usr/include/libkern" -include "$AVAIL" -D_DARWIN_C_SOURCE -Iinclude)

# Portable C engines
ENGINE_OBJS=()
for s in src/*.c; do
  o="$OBJ/engine_$(basename "$s" .c).o"
  clang-19 "${CFLAGS_C[@]}" -c "$s" -o "$o"
  ENGINE_OBJS+=("$o")
done

compile_objc() {
  local src="$1" obj="$2"
  "${CC[@]}" -c "$src" -o "$obj"
}

link_dylib() {
  local out="$1" install="$2"; shift 2
  "${LD[@]}" -dylib -install_name "$install" -compatibility_version 1.0.0 -current_version 1.0.0 \
    "$@" "$SDK/usr/lib/libz.dylib" "$SDK/usr/lib/libSystem.B.dylib" -o "$out"
}

# EventKit (missing framework)
compile_objc darwin/EventKit.m "$OBJ/EventKit.o"
link_dylib "$OUT/EventKit" /System/Library/Frameworks/EventKit.framework/Versions/A/EventKit \
  "$OBJ/EventKit.o" "${ENGINE_OBJS[@]}" "$SDK/usr/lib/libobjc.A.dylib" "$SDK/usr/lib/libFoundation.dylib"

# MapKit
compile_objc darwin/MapKit.m "$OBJ/MapKit.o"
link_dylib "$OUT/MapKit" /System/Library/Frameworks/MapKit.framework/Versions/A/MapKit \
  "$OBJ/MapKit.o" "${ENGINE_OBJS[@]}" "$SDK/usr/lib/libobjc.A.dylib" "$SDK/usr/lib/libFoundation.dylib" \
  -framework AppKit

# SceneKit
compile_objc darwin/SceneKit.m "$OBJ/SceneKit.o"
link_dylib "$OUT/SceneKit" /System/Library/Frameworks/SceneKit.framework/Versions/A/SceneKit \
  "$OBJ/SceneKit.o" "${ENGINE_OBJS[@]}" "$SDK/usr/lib/libobjc.A.dylib" "$SDK/usr/lib/libFoundation.dylib" \
  -framework AppKit

# Foundation gaps companion
compile_objc darwin/FoundationGaps.m "$OBJ/FoundationGaps.o"
link_dylib "$OUT/libOMW_FoundationGaps.dylib" /usr/lib/libOMW_FoundationGaps.dylib \
  "$OBJ/FoundationGaps.o" "${ENGINE_OBJS[@]}" "$SDK/usr/lib/libobjc.A.dylib" "$SDK/usr/lib/libFoundation.dylib"

# PDFKit companion
compile_objc darwin/PDFKit_companion.m "$OBJ/PDFKit_companion.o"
link_dylib "$OUT/libOMW_PDFKitReal.dylib" /usr/lib/libOMW_PDFKitReal.dylib \
  "$OBJ/PDFKit_companion.o" "${ENGINE_OBJS[@]}" "$SDK/usr/lib/libobjc.A.dylib" "$SDK/usr/lib/libFoundation.dylib" \
  -framework AppKit -lz

# AVFAudio companion
compile_objc darwin/AVFAudio_companion.m "$OBJ/AVFAudio_companion.o"
link_dylib "$OUT/libOMW_AVFAudioReal.dylib" /usr/lib/libOMW_AVFAudioReal.dylib \
  "$OBJ/AVFAudio_companion.o" "${ENGINE_OBJS[@]}" "$SDK/usr/lib/libobjc.A.dylib" "$SDK/usr/lib/libFoundation.dylib"

# QuartzCore companion
compile_objc darwin/QuartzCore_companion.m "$OBJ/QuartzCore_companion.o"
link_dylib "$OUT/libOMW_QuartzCoreReal.dylib" /usr/lib/libOMW_QuartzCoreReal.dylib \
  "$OBJ/QuartzCore_companion.o" "${ENGINE_OBJS[@]}" "$SDK/usr/lib/libobjc.A.dylib" "$SDK/usr/lib/libFoundation.dylib" \
  -framework QuartzCore -framework CoreGraphics

# WebKit companion
compile_objc darwin/WebKit_companion.m "$OBJ/WebKit_companion.o"
link_dylib "$OUT/libOMW_WebKitReal.dylib" /usr/lib/libOMW_WebKitReal.dylib \
  "$OBJ/WebKit_companion.o" "${ENGINE_OBJS[@]}" "$SDK/usr/lib/libobjc.A.dylib" "$SDK/usr/lib/libFoundation.dylib"

# UniformTypeIdentifiers (if we ship a replacement/companion)
compile_objc darwin/UniformTypeIdentifiers.m "$OBJ/UniformTypeIdentifiers.o"
link_dylib "$OUT/libOMW_UTType.dylib" /usr/lib/libOMW_UTType.dylib \
  "$OBJ/UniformTypeIdentifiers.o" "${ENGINE_OBJS[@]}" "$SDK/usr/lib/libobjc.A.dylib" "$SDK/usr/lib/libFoundation.dylib"

# Security keychain companion
clang-19 -target x86_64-apple-macos26.5 -O2 -fPIC -isysroot "$SDK" -Iinclude -D_DARWIN_C_SOURCE \
  -c darwin/Security_keychain.c -o "$OBJ/Security_keychain.o"
link_dylib "$OUT/libOMW_Keychain.dylib" /usr/lib/libOMW_Keychain.dylib \
  "$OBJ/Security_keychain.o" "${ENGINE_OBJS[@]}" "$SDK/usr/lib/libCoreFoundation.dylib"

# Additional frameworks companion
compile_objc darwin/MoreFrameworks.m "$OBJ/MoreFrameworks.o"
link_dylib "$OUT/libOMW_MoreFrameworks.dylib" /usr/lib/libOMW_MoreFrameworks.dylib \
  "$OBJ/MoreFrameworks.o" "${ENGINE_OBJS[@]}" "$SDK/usr/lib/libobjc.A.dylib" "$SDK/usr/lib/libFoundation.dylib"

compile_objc darwin/RemainingFrameworks.m "$OBJ/RemainingFrameworks.o"
link_dylib "$OUT/libOMW_RemainingFrameworks.dylib" /usr/lib/libOMW_RemainingFrameworks.dylib \
  "$OBJ/RemainingFrameworks.o" "${ENGINE_OBJS[@]}" "$SDK/usr/lib/libobjc.A.dylib" "$SDK/usr/lib/libFoundation.dylib"

# AppKit launch bridge: NSHostingView / NSHostingController and a Cocoa smoke entry.
compile_objc darwin/AppKitLaunch.m "$OBJ/AppKitLaunch.o"
link_dylib "$OUT/libOMW_AppKitLaunch.dylib" /usr/lib/libOMW_AppKitLaunch.dylib \
  "$OBJ/AppKitLaunch.o" "${ENGINE_OBJS[@]}" "$SDK/usr/lib/libobjc.A.dylib" "$SDK/usr/lib/libFoundation.dylib" \
  "$SDK/System/Library/Frameworks/AppKit.framework/Versions/A/AppKit"

# Cocoa smoke executable and guest load check
clang-19 -target x86_64-apple-macos10.13 -isysroot "$SDK" -F "$SDK/System/Library/Frameworks" \
  -fobjc-arc -fblocks -c darwin/cocoa_smoke.m -o "$OBJ/cocoa_smoke.o"
ld64.lld-19 -arch x86_64 -platform_version macos 26.5 26.5 -e _main -syslibroot "$SDK" \
  "$OBJ/cocoa_smoke.o" "$OBJ/AppKitLaunch.o" "${ENGINE_OBJS[@]}" \
  "$SDK/System/Library/Frameworks/AppKit.framework/Versions/A/AppKit" \
  "$SDK/usr/lib/libFoundation.dylib" "$SDK/usr/lib/libobjc.A.dylib" \
  "$SDK/usr/lib/libz.dylib" "$SDK/usr/lib/libSystem.B.dylib" -o "$OUT/omw-cocoa-smoke"

clang-19 -target x86_64-apple-macos10.13 -isysroot "$SDK" -O2 \
  -c tools/omw_guest_check.c -o "$OBJ/omw_guest_check.o"
printf '%s\n' '.text' '.globl "_setenv$UNIX2003"' '"_setenv$UNIX2003":' '    jmp _setenv' > "$OBJ/setenv_tramp.s"
clang-19 -target x86_64-apple-macos10.13 -isysroot "$SDK" -c "$OBJ/setenv_tramp.s" -o "$OBJ/setenv_tramp.o"
ld64.lld-19 -arch x86_64 -platform_version macos 26.5 26.5 -e _main -syslibroot "$SDK" \
  "$OBJ/omw_guest_check.o" "$OBJ/setenv_tramp.o" \
  "$SDK/usr/lib/libobjc.A.dylib" "$SDK/usr/lib/libSystem.B.dylib" \
  -o "$OUT/omw-guest-check"

bash tools/build_posix.sh

echo "darwin builds:"
ls -l "$OUT"
for b in "$OUT"/*; do
  echo "== $b =="
  llvm-nm-19 -gU "$b" | head -20 || true
done
