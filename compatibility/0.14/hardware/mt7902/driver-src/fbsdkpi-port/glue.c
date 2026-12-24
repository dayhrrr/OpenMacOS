/* SPDX-License-Identifier: BSD-3-Clause-Clear */
/*
 * PureDarwin fbsdkpi / linuxkpi glue blueprint for openwrt/mt76 MT7902 (mt7921e).
 * Intended to be compiled inside PureDarwin's src/Kernel/Extensions/PDFBSDmt7902/
 * alongside FBSDKPI_LINUXKPI_WLAN_SOURCES (linux_80211.c, pd_lkpi_wlan.c, pd_wpa.c)
 * and FBSDKPI_NET80211_SOURCES.
 *
 * Firmware lookup: PureDarwin's linux_firmware.c resolves request_firmware() against
 * /Library/Firmware/mediatek/WIFI_MT7902_patch_mcu_1_1_hdr.bin and
 * /Library/Firmware/mediatek/WIFI_RAM_CODE_MT7902_1.bin.
 */

#ifdef PUREDARWIN_FBSDKPI_BUILD
#include <linux/module.h>
#include <linux/pci.h>

extern struct pci_driver mt7921_pci_driver;

int pd_mt7902_fbsdkpi_init(void) {
    return pci_register_driver(&mt7921_pci_driver);
}

void pd_mt7902_fbsdkpi_exit(void) {
    pci_unregister_driver(&mt7921_pci_driver);
}
#endif
