#!/usr/bin/env bash
# Regenerate all stub sources from specs/, build them, and verify Mach-O output.
# Also builds and verifies the thin-framework companions from specs/thin-companions/.
set -euo pipefail
cd "$(dirname "$0")"
export OPENMAC_SDK="${OPENMAC_SDK:-${SDK:-${OPENMAC_WORK:-/workspace/openmacos-work}/sdk}}"
export SDK="$OPENMAC_SDK"
export OPENMAC_REPO="${OPENMAC_REPO:-$(cd ../../.. && pwd)}"
export OPENMAC_AVAILABILITY_H="${OPENMAC_AVAILABILITY_H:-$OPENMAC_REPO/compatibility/0.9/Source/Sources/availability-compat.h}"
python3 gen_framework_stub.py specs/[A-Z_]*.json -o generated
# PhotosUI is not in PureDarwin; _PhotosUI_SwiftUI needs a local OpenMac PhotosUI binary to link.
mkdir -p inventory/overlay-bins
if [[ ! -f inventory/overlay-bins/PhotosUI ]]; then
  for cand in \
      "${OPENMAC_PHOTOSUI:-}" \
      "${OPENMAC_WORK:-/workspace/openmacos-work}/overlays/0.13/OpenMac-0.13-Test-Overlay/overlay/payload/PhotosUI" \
      "$OPENMAC_REPO/builds/OpenMac-0.13-Test-Overlay.zip"; do
    if [[ -f "$cand" && "$cand" == *.zip ]]; then
      tmp=$(mktemp -d)
      unzip -qo "$cand" 'OpenMac-0.13-Test-Overlay/overlay/payload/PhotosUI' -d "$tmp" || true
      if [[ -f "$tmp/OpenMac-0.13-Test-Overlay/overlay/payload/PhotosUI" ]]; then
        cp "$tmp/OpenMac-0.13-Test-Overlay/overlay/payload/PhotosUI" inventory/overlay-bins/PhotosUI
      fi
      rm -rf "$tmp"
    elif [[ -n "$cand" && -f "$cand" ]]; then
      cp "$cand" inventory/overlay-bins/PhotosUI
    fi
    [[ -f inventory/overlay-bins/PhotosUI ]] && break
  done
fi
fail=0
for d in generated/*/; do
  [ -x "$d/build.sh" ] || continue
  if [[ "$(basename "$d")" == "_PhotosUI_SwiftUI" && ! -f inventory/overlay-bins/PhotosUI ]]; then
    echo "SKIP _PhotosUI_SwiftUI: local PhotosUI binary not found"
    continue
  fi
  if ! "$d"/build.sh >/dev/null; then
    echo "FAIL build $(basename "$d")"
    fail=1
  fi
done
python3 tools/verify_stubs.py generated | tee build-test/verification.txt
python3 tools/gen_thin_companion.py specs/thin-companions/{AVFAudio,AVKit,CloudKit,ColorSync,PDFKit,WebKit}.json -o generated/thin-companions
for d in generated/thin-companions/*/; do "$d"/build.sh >/dev/null; done
python3 tools/verify_thin_companions.py | tee build-test/thin-companions/verification.txt
exit $fail
