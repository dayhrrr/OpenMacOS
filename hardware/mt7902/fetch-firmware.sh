#!/usr/bin/env bash
# Fetch official MT7902 firmware from upstream linux-firmware into a local
# directory. Blobs are never committed to this repository.
set -euo pipefail

DEST="${1:-${MT7902_FW_DIR:-firmware/mediatek}}"
BASE="${LINUX_FIRMWARE_BASE:-https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/plain/mediatek}"

mkdir -p "$DEST"
for f in WIFI_MT7902_patch_mcu_1_1_hdr.bin WIFI_RAM_CODE_MT7902_1.bin BT_RAM_CODE_MT7902_1_1_hdr.bin; do
    echo "Fetching $f -> $DEST/$f"
    curl -fL --retry 3 -o "$DEST/$f" "$BASE/$f"
done

echo
echo "SHA-256:"
sha256sum "$DEST"/WIFI_MT7902_patch_mcu_1_1_hdr.bin \
          "$DEST"/WIFI_RAM_CODE_MT7902_1.bin \
          "$DEST"/BT_RAM_CODE_MT7902_1_1_hdr.bin
echo
echo "Install on PureDarwin/OpenMac at /Library/Firmware/mediatek/"
echo "Do not commit these files."
