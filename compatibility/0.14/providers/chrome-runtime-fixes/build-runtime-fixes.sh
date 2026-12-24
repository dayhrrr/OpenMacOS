#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Paths default to this checkout; override with OPENMAC_SDK / OPENMAC_REPO / OPENMAC_WORK.
RF="${OPENMAC_RUNTIME_FIXES_DIR:-$HERE}"
SDK="${OPENMAC_SDK:-${OPENMAC_WORK:-/workspace/openmacos-work}/sdk}"
REPO="${OPENMAC_REPO:-$(cd "$HERE/../../../.." && pwd)}"
OUT="$RF/out"
OBJ=$(mktemp -d)
trap 'rm -rf "$OBJ"' EXIT

mkdir -p "$OUT/payload" "$OUT/fixtures"

CC="clang-19"
LD="ld64.lld-19"
FRAMEWORKS="$SDK/System/Library/Frameworks"
AVAIL="$REPO/compatibility/0.9/Source/Sources/availability-compat.h"

COMPILE=(
  "$CC" -target x86_64-apple-macos26.5 -O2 -fPIC -fblocks
  -isystem "$SDK/usr/include" -F "$FRAMEWORKS" -include "$AVAIL"
  -D_DARWIN_C_SOURCE -D__DARWIN_ONLY_UNIX_CONFORMANCE=1
  -Wno-nullability-completeness -Wno-literal-range -Wno-swift-name-attribute
)
LINK=(
  "$LD" -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -syslibroot "$SDK"
)

SYSTEM="$SDK/usr/lib/libSystem.B.dylib"
OBJC="$SDK/usr/lib/libobjc.A.dylib"
FOUNDATION="$SDK/usr/lib/libFoundation.dylib"
APPKIT_A="$FRAMEWORKS/AppKit.framework/Versions/A/AppKit"
APPKIT_C="$FRAMEWORKS/AppKit.framework/Versions/C/AppKit"
COREVIDEO="$FRAMEWORKS/CoreVideo.framework/Versions/A/CoreVideo"
SKYLIGHT_ORIG="$SDK/System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/SkyLight"

TARGETS="$OBJ/targets.tsv"
: > "$TARGETS"

# 1. Build libOpenMacAppKitCompat.dylib & append LC_REEXPORT_DYLIB to copy of AppKit/Versions/C/AppKit
"${COMPILE[@]}" -c "$RF/src/OpenMacAppKitCompat.m" -o "$OBJ/OpenMacAppKitCompat.o"
"${LINK[@]}" -dylib -install_name /usr/lib/libOpenMacAppKitCompat.dylib   -compatibility_version 1 -current_version 1   "$OBJ/OpenMacAppKitCompat.o" "$SYSTEM" "$OBJC" "$FOUNDATION" "$APPKIT_A"   -o "$OUT/payload/libOpenMacAppKitCompat.dylib"
printf '%s	%s
' libOpenMacAppKitCompat.dylib /usr/lib/libOpenMacAppKitCompat.dylib >> "$TARGETS"

APPKIT_C_SHA=$(sha256sum "$APPKIT_C" | awk '{print $1}')
python3 "$RF/scripts/patch-reexport.py" "$APPKIT_C" "$OUT/payload/AppKit"   "$APPKIT_C_SHA" /System/Library/Frameworks/AppKit.framework/Versions/C/AppKit   /usr/lib/libOpenMacAppKitCompat.dylib
printf '%s	%s	%s
' AppKit /System/Library/Frameworks/AppKit.framework/Versions/C/AppKit "$APPKIT_C_SHA" >> "$TARGETS"

# 2. Build libOpenMacSandboxExtCompat.dylib & PREPEND LC_REEXPORT_DYLIB ahead of libsystem_c.dylib in copy of libSystem.B.dylib
"${COMPILE[@]}" -c "$RF/src/OpenMacSandboxExtCompat.c" -o "$OBJ/OpenMacSandboxExtCompat.o"
"${LINK[@]}" -dylib -install_name /usr/lib/libOpenMacSandboxExtCompat.dylib   -compatibility_version 1 -current_version 1   "$OBJ/OpenMacSandboxExtCompat.o" "$SYSTEM"   -o "$OUT/payload/libOpenMacSandboxExtCompat.dylib"
printf '%s	%s
' libOpenMacSandboxExtCompat.dylib /usr/lib/libOpenMacSandboxExtCompat.dylib >> "$TARGETS"

LIBSYS_SHA=$(sha256sum "$SYSTEM" | awk '{print $1}')
python3 "$RF/scripts/patch-reexport.py" --prepend "$SYSTEM" "$OUT/payload/libSystem.B.dylib"   "$LIBSYS_SHA" /usr/lib/libSystem.B.dylib /usr/lib/libOpenMacSandboxExtCompat.dylib
printf '%s	%s	%s
' libSystem.B.dylib /usr/lib/libSystem.B.dylib "$LIBSYS_SHA" >> "$TARGETS"

# 3. Build replacement SkyLight (retains 100% of original exports + real CVDisplayLink backing)
"${COMPILE[@]}" -c "$RF/src/SkyLight.c" -o "$OBJ/SkyLight.o"
"${LINK[@]}" -dylib -install_name /System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/SkyLight   -compatibility_version 1 -current_version 1   "$OBJ/SkyLight.o" "$COREVIDEO" "$SYSTEM"   -o "$OUT/payload/SkyLight"
SKYLIGHT_SHA=$(sha256sum "$SKYLIGHT_ORIG" | awk '{print $1}')
printf '%s	%s	%s
' SkyLight /System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/SkyLight "$SKYLIGHT_SHA" >> "$TARGETS"

# 4. Build native verification fixture linking our patched AppKit, libSystem.B.dylib, and SkyLight
"${COMPILE[@]}" -c "$RF/src/ChromeRuntimeFixesFixture.m" -o "$OBJ/ChromeRuntimeFixesFixture.o"
"${LINK[@]}" "$OBJ/ChromeRuntimeFixesFixture.o" "$OUT/payload/libOpenMacSandboxExtCompat.dylib" "$OUT/payload/libOpenMacAppKitCompat.dylib" "$SYSTEM" "$OBJC" "$FOUNDATION" "$APPKIT_A" "$OUT/payload/SkyLight" "$COREVIDEO" -o "$OUT/fixtures/chrome-runtime-fixes-fixture"

# 5. Emit manifest-runtime-fixes.json + out/manifest.json
python3 - "$OUT/payload" "$TARGETS" "$RF/manifest-runtime-fixes.json" "$OUT/manifest.json" <<'PY'
import hashlib, json, sys
from pathlib import Path

payload = Path(sys.argv[1])
targets = Path(sys.argv[2])
entries = []
for line in targets.read_text().splitlines():
    parts = line.split("\t")
    name, target = parts[0], parts[1]
    entry = {
        "file": name,
        "target": target,
        "sha256": hashlib.sha256((payload / name).read_bytes()).hexdigest(),
    }
    if len(parts) > 2:
        entry["previous"] = parts[2]
    entries.append(entry)
manifest = {"format": 1, "files": entries}
text = json.dumps(manifest, indent=2) + "\n"
Path(sys.argv[3]).write_text(text)
Path(sys.argv[4]).write_text(text)
PY

echo "RUNTIME_FIXES_BUILD_OK"
ls -lh "$OUT/payload/" "$OUT/fixtures/"
