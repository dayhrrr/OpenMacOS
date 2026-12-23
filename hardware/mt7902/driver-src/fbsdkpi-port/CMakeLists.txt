# Blueprint for integrating upstream openwrt/mt76 (BSD-3-Clause-Clear, commit ddead0a7)
# into PureDarwin 2026.12's src/Kernel/Extensions/PDFBSDmt7902/ using fbsdkpi + linuxkpi + net80211.
# Modeled directly after PureDarwin's src/Kernel/Extensions/PDFBSDiwlwifi/CMakeLists.txt.

include("${CMAKE_CURRENT_SOURCE_DIR}/../../fbsdkpi/fbsdkpi.cmake")

set(PDFBSDMT7902_SOURCES
    "${CMAKE_CURRENT_SOURCE_DIR}/glue.c")

# Minimal BSD-3-Clause-Clear file set from openwrt/mt76 needed for MT7902 (PCIe Connac2):
foreach(src
    mmio.c util.c dma.c mac80211.c eeprom.c tx.c agg-rx.c mcu.c pci.c
    mt76_connac_mcu.c mt76_connac_mac.c mt76_connac3_mac.c
    mt792x_core.c mt792x_mac.c mt792x_dma.c mt792x_acpi_sar.c
    mt7921/pci.c mt7921/pci_mac.c mt7921/pci_mcu.c
    mt7921/init.c mt7921/main.c mt7921/mac.c mt7921/mcu.c mt7921/regd.c)
    list(APPEND PDFBSDMT7902_SOURCES "${CMAKE_CURRENT_SOURCE_DIR}/mt76/${src}")
endforeach()

add_fbsdkpi_driver(PDFBSDmt7902
    SHARED
    CLASS PDFBSDmt7902
    BUNDLE_IDENTIFIER org.puredarwin.driver.PDFBSDmt7902
    LINUXKPI
    LINUXKPI_WLAN
    NET80211
    SOURCES ${PDFBSDMT7902_SOURCES})
