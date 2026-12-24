#!/usr/bin/env bash
# Fresh-clone build of OpenMac 0.14 providers, AppKit runtime fixes, and framework stubs.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
export OPENMAC_REPO="${OPENMAC_REPO:-$ROOT}"
export OPENMAC_WORK="${OPENMAC_WORK:-$ROOT/../openmacos-work}"
export OPENMAC_SDK="${OPENMAC_SDK:-$OPENMAC_WORK/sdk}"
COMPAT="$ROOT/compatibility/0.14"

if [[ ! -d "$OPENMAC_SDK/System/Library/Frameworks" ]]; then
  echo "OPENMAC_SDK=$OPENMAC_SDK is missing. Extract usr/lib, usr/include and System/Library/Frameworks from a PureDarwin 2026.12 image." >&2
  exit 2
fi

echo "== AppKit runtime fixes =="
bash "$COMPAT/providers/build-appkit-runtime-fixes.sh" "$COMPAT/providers/out"

echo "== shared runtime providers =="
bash "$COMPAT/providers/runtime/build-runtime-providers.sh"

echo "== chrome providers =="
bash "$COMPAT/providers/chrome/build-chrome-providers.sh"
bash "$COMPAT/providers/chrome-runtime-fixes/build-runtime-fixes.sh"

echo "== ghostty providers =="
bash "$COMPAT/providers/ghostty/build-ghostty-providers.sh"

echo "== word providers =="
bash "$COMPAT/providers/word/build-word-providers.sh"

echo "== framework stubs =="
(
  cd "$COMPAT/apple-compat-audit"
  export SDK="$OPENMAC_SDK"
  export OPENMAC_SDK
  ./build_all.sh
)

echo "== host layout math =="
gcc -O2 -o /tmp/openmac-layout-math "$COMPAT/tools/test_layout_math.c" -lm
/tmp/openmac-layout-math

echo "BUILD_FROM_CLONE_OK"
