#!/bin/sh
# PureDarwin / OpenMac guest hardware probe. POSIX sh; no bash required.
echo "=== OpenMac hardware probe ==="
uname -a 2>/dev/null || true
echo "--- PCI ---"
if [ -x /usr/sbin/ioreg ]; then
    /usr/sbin/ioreg -r -c IOPCIDevice -l -w 0 2>/dev/null | \
        grep -E 'vendor-id|device-id|class-code|IOName|subsystem' | head -n 80
else
    echo "ioreg not available"
fi
echo "--- Wi-Fi ---"
if [ -x /usr/sbin/wifiutil ]; then
    /usr/sbin/wifiutil info 2>/dev/null || echo "wifiutil: no interface"
else
    echo "wifiutil not available"
fi
echo "--- firmware blobs (presence only) ---"
for f in \
    /Library/Firmware/mediatek/WIFI_MT7902_patch_mcu_1_1_hdr.bin \
    /Library/Firmware/mediatek/WIFI_RAM_CODE_MT7902_1.bin \
    /Library/Firmware/mediatek/BT_RAM_CODE_MT7902_1_1_hdr.bin
do
    if [ -f "$f" ]; then echo "present $f"; else echo "missing $f"; fi
done
echo "--- framebuffer / graphics ---"
echo "SWC_WAIT_HW_FB=${SWC_WAIT_HW_FB:-unset}"
ls /System/Library/Extensions 2>/dev/null | grep -Ei 'amd|radeon|gpu|framebuffer' || true
echo "=== done ==="
