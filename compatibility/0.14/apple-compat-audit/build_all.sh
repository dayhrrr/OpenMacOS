#!/usr/bin/env bash
# Regenerate all stub sources from specs/, build them, and verify Mach-O output.
# Also builds and verifies the thin-framework companions from specs/thin-companions/.
set -euo pipefail
cd "$(dirname "$0")"
python3 gen_framework_stub.py specs/[A-Z_]*.json -o generated
for d in generated/*/; do [ -x "$d/build.sh" ] || continue; "$d"/build.sh >/dev/null; done
python3 tools/verify_stubs.py generated | tee build-test/verification.txt
python3 tools/gen_thin_companion.py specs/thin-companions/{AVFAudio,AVKit,CloudKit,ColorSync,PDFKit,WebKit}.json -o generated/thin-companions
for d in generated/thin-companions/*/; do "$d"/build.sh >/dev/null; done
python3 tools/verify_thin_companions.py | tee build-test/thin-companions/verification.txt
