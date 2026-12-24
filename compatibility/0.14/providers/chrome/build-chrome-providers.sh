#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Paths default to this checkout; override with OPENMAC_SDK / OPENMAC_REPO / OPENMAC_WORK.
# Sources live next to this script in the repository (parallel-chrome/ in the original work tree).
WORK="${OPENMAC_CHROME_DIR:-$HERE}"
if [ ! -f "$WORK/login.c" ] && [ -f "$WORK/providers/login.c" ]; then PROVIDERS="$WORK/providers"; else PROVIDERS="$WORK"; fi
SDK="${OPENMAC_SDK:-${OPENMAC_WORK:-/workspace/openmacos-work}/sdk}"
REPO="${OPENMAC_REPO:-$(cd "$HERE/../../../.." && pwd)}"
OUT="$WORK/out"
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
  -Wno-nullability-completeness -Wno-literal-range
)
LINK=(
  "$LD" -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -syslibroot "$SDK"
)

SYSTEM="$SDK/usr/lib/libSystem.B.dylib"
OBJC="$SDK/usr/lib/libobjc.A.dylib"
CF="$SDK/usr/lib/libCoreFoundation.dylib"
FOUNDATION="$SDK/usr/lib/libFoundation.dylib"
APPKIT="$FRAMEWORKS/AppKit.framework/Versions/A/AppKit"
APPSERVICES="$FRAMEWORKS/ApplicationServices.framework/Versions/A/ApplicationServices"
COREMEDIA="$FRAMEWORKS/CoreMedia.framework/Versions/A/CoreMedia"

TARGETS="$OBJ/targets.tsv"
: > "$TARGETS"

link_provider() {
  local name=$1 install_name=$2
  shift 2
  "${LINK[@]}" -dylib -install_name "$install_name" -compatibility_version 1 -current_version 1     "$@" -o "$OUT/payload/$name"
  printf '%s	%s
' "$name" "$install_name" >> "$TARGETS"
}

# 1. PrivateFrameworks/login.framework/Versions/A/login
"${COMPILE[@]}" -c "$PROVIDERS/login.c" -o "$OBJ/login.o"
link_provider login /System/Library/PrivateFrameworks/login.framework/Versions/A/login   "$OBJ/login.o" "$SYSTEM"

# 2. ApplicationServices/Frameworks/HIServices.framework/HIServices (re-exports ApplicationServices)
"${COMPILE[@]}" -c "$PROVIDERS/HIServices.c" -o "$OBJ/HIServices.o"
link_provider HIServices   /System/Library/Frameworks/ApplicationServices.framework/Frameworks/HIServices.framework/HIServices   "$OBJ/HIServices.o" -reexport_library "$APPSERVICES" "$SYSTEM"

# 3. PrivateFrameworks/ViewBridge.framework/Versions/A/ViewBridge
"${COMPILE[@]}" -c "$PROVIDERS/ViewBridge.m" -o "$OBJ/ViewBridge.o"
link_provider ViewBridge /System/Library/PrivateFrameworks/ViewBridge.framework/Versions/A/ViewBridge   "$OBJ/ViewBridge.o" "$SYSTEM" "$OBJC" "$FOUNDATION" "$APPKIT"

# 4. Reference CoreMedia audio compat dylib (NOT overlaid onto root.ext4 since root.ext4 CoreMedia already has it)
"${COMPILE[@]}" -c "$PROVIDERS/CoreMediaAudioCompat.c" -o "$OBJ/CoreMediaAudioCompat.o"
"${LINK[@]}" -dylib -install_name /usr/lib/libOpenMacCoreMediaAudioCompat.dylib   -compatibility_version 1 -current_version 1   "$OBJ/CoreMediaAudioCompat.o" "$SYSTEM" "$CF"   -o "$OUT/libOpenMacCoreMediaAudioCompat.dylib"

# 5. Build native verification fixture
"${COMPILE[@]}" -c "$WORK/fixtures/ChromeProvidersFixture.m" -o "$OBJ/ChromeProvidersFixture.o"
"${LINK[@]}" "$OBJ/ChromeProvidersFixture.o"   "$SYSTEM" "$OBJC" "$CF" "$FOUNDATION" "$APPKIT" "$COREMEDIA"   "$OUT/payload/login" "$OUT/payload/HIServices" "$OUT/payload/ViewBridge"   -o "$OUT/fixtures/chrome-providers-fixture"

# 6. Emit OpenMac 0.13-compatible manifest-fragment.json + overlay/manifest.json for verification
python3 - "$OUT/payload" "$TARGETS" "$WORK/manifest-fragment.json" "$OUT/manifest.json" <<'PY'
import hashlib, json, sys
from pathlib import Path

payload = Path(sys.argv[1])
targets = Path(sys.argv[2])
entries = []
for line in targets.read_text().splitlines():
    name, install_name = line.split("\t")
    entries.append({
        "file": name,
        "target": install_name,
        "sha256": hashlib.sha256((payload / name).read_bytes()).hexdigest(),
    })
manifest = {"format": 1, "files": entries}
text = json.dumps(manifest, indent=2) + "\n"
Path(sys.argv[3]).write_text(text)
Path(sys.argv[4]).write_text(text)
PY

echo "BUILD_OK"
ls -lh "$OUT/payload/" "$OUT/fixtures/" "$OUT/libOpenMacCoreMediaAudioCompat.dylib"
