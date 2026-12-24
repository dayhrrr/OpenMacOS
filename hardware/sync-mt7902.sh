#!/usr/bin/env bash
# Keep the 0.14 compatibility copy of the MT7902 driver sources aligned with hardware/mt7902.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/hardware/mt7902/driver-src"
DST="$ROOT/compatibility/0.14/hardware/mt7902/driver-src"
mkdir -p "$DST/fbsdkpi-port"
for f in PDMT7902Controller.cpp PDMT7902Controller.hpp Info.plist \
         mt7902_hw.c mt7902_hw.h mt7902_regs.h test_mt7902.c build-mt7902.sh \
         verify_real_fw.c; do
    if [ -f "$SRC/$f" ]; then
        cp -f "$SRC/$f" "$DST/$f"
    fi
done
cp -f "$SRC/fbsdkpi-port/"* "$DST/fbsdkpi-port/"
cp -f "$ROOT/hardware/mt7902/mt7902-driver-report.md" \
      "$ROOT/compatibility/0.14/hardware/mt7902/docs/mt7902-driver-report.md"
# Keep verify_real_fw.c path-clean in src-build as well.
cp -f "$SRC/verify_real_fw.c" "$ROOT/compatibility/0.14/hardware/mt7902/src-build/verify_real_fw.c"
echo "Synced MT7902 sources from hardware/mt7902 to compatibility/0.14/hardware/mt7902"
