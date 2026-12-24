#!/usr/bin/env bash
# Host-side Track 5 tests: MT7902, graphics compositor, ISO/GPT, touchpad gestures.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "======== MT7902 ========"
bash hardware/mt7902/driver-src/build-mt7902.sh

echo "======== Graphics ========"
gcc -std=c11 -Wall -Wextra -Werror -O2 -I hardware/graphics \
    hardware/graphics/pd_gfx.c hardware/graphics/test_pd_gfx.c -o /tmp/test_pd_gfx
/tmp/test_pd_gfx

echo "======== GPT / ISO ========"
python3 hardware/boot/make-test-gpt.py /tmp/openmac-test.img
python3 hardware/boot/inspect_image.py /tmp/openmac-test.img
bash hardware/boot/make-boot-iso.sh /tmp/openmac-test.img /tmp/openmac-test.iso
python3 - <<'PY'
from pathlib import Path
iso = Path("/tmp/openmac-test.iso")
assert iso.is_file() and iso.stat().st_size > 32768, iso.stat().st_size
print(f"[PASS] ISO created ({iso.stat().st_size} bytes)")
PY

echo "======== Touchpad gestures ========"
"${CXX:-g++}" -std=c++17 -Wall -Wextra -Werror -I hardware/input -I archive/PureDarwin-Acer-Touchpad-v0.1/tools \
    hardware/input/gesture_test.cpp -o /tmp/pd-gesture-test
/tmp/pd-gesture-test
PYTHONDONTWRITEBYTECODE=1 python3 archive/PureDarwin-Acer-Touchpad-v0.1/tests/test_detect.py

echo "======== Probe (this host, informational) ========"
python3 hardware/probe/pd-hw-probe.py >/tmp/pd-hw-probe.json
python3 - <<'PY'
import json
from pathlib import Path
r = json.loads(Path("/tmp/pd-hw-probe.json").read_text())
assert "pci" in r and "usb" in r
print(f"[PASS] probe collected {len(r['pci'])} PCI and {len(r['usb'])} USB devices")
PY

echo "ALL TRACK 5 HOST TESTS PASSED"
