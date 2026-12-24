#!/usr/bin/env bash
# Build libOpenMacAppKitStatusItemFix.dylib from AppKitRuntimeFixes.m
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SDK="${OPENMAC_SDK:-${OPENMAC_WORK:-/workspace/openmacos-work}/sdk}"
REPO="${OPENMAC_REPO:-$(cd "$HERE/../../.." && pwd)}"
OUT="${1:-$HERE/out}"
mkdir -p "$OUT"
AVAIL="$REPO/compatibility/0.9/Source/Sources/availability-compat.h"
CC=(clang-19 -target x86_64-apple-macos26.5 -O2 -fPIC -fblocks
    -isystem "$SDK/usr/include" -F "$SDK/System/Library/Frameworks" -include "$AVAIL"
    -D_DARWIN_C_SOURCE -Wno-nullability-completeness -Wno-deprecated-declarations)
LD=(ld64.lld-19 -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -syslibroot "$SDK")
"${CC[@]}" -c "$HERE/AppKitRuntimeFixes.m" -o "$OUT/AppKitRuntimeFixes.o"
"${LD[@]}" -dylib -install_name /usr/lib/libOpenMacAppKitStatusItemFix.dylib \
  -compatibility_version 1 -current_version 1 \
  "$OUT/AppKitRuntimeFixes.o" \
  "$SDK/usr/lib/libSystem.B.dylib" "$SDK/usr/lib/libobjc.A.dylib" \
  "$SDK/usr/lib/libFoundation.dylib" "$SDK/usr/lib/libCoreFoundation.dylib" \
  "$SDK/System/Library/Frameworks/AppKit.framework/Versions/A/AppKit" \
  "$SDK/usr/lib/libCoreGraphicsObjC.dylib" \
  -o "$OUT/libOpenMacAppKitStatusItemFix.dylib"
python3 - "$OUT" <<'PY'
import hashlib, json, sys
from pathlib import Path
out = Path(sys.argv[1])
dylib = out / "libOpenMacAppKitStatusItemFix.dylib"
entry = {
    "file": dylib.name,
    "target": "/usr/lib/libOpenMacAppKitStatusItemFix.dylib",
    "sha256": hashlib.sha256(dylib.read_bytes()).hexdigest(),
}
(out / "manifest-appkit-runtime-fixes.json").write_text(json.dumps({"format": 1, "files": [entry]}, indent=2) + "\n")
print(f"built {dylib} ({dylib.stat().st_size} bytes)")
PY
