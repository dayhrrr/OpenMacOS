# MediaTek MT7902 (PCI `14c3:7902`) Wi-Fi Driver Report for OpenMacOS / PureDarwin

**Date:** December 23, 2026  
**Target Hardware:** Acer Aspire A315-24P (AMD Mendocino / MediaTek MT7902 Filogic 310 Wi-Fi 6E + BT combo card)  
**Verified PCI Identity:** `14c3:7902` (Subsystem `1a3b:5524` AzureWave, PCI Class `02-80` Network Controller) — verified via [Linux Hardware Probe #1e84221951](https://linux-hardware.org/?probe=1e84221951) and `archive/PureDarwin-Acer-source/PureDarwin-Acer.patch` (`pd-radio-check`).  
**Target OS:** PureDarwin 2026.12 (build 834, commit `4edd63a20f65ca941233ee7cd4da01fe5e4f0953`, **Darwin 25.5.0 / XNU 12377**).

---

## 1. Executive Summary & Honest Status

1. **Upstream open-source MT7902 driver exists as of late 2026:** Mainline **Linux 7.1** and **`openwrt/mt76`** (`master`, commit `ddead0a725dee429bfd4a07be0402c880325ae27`) officially support MediaTek MT7902 (`14c3:7902`) inside the `mt7921` / `mt792x` Connac2 driver under the permissive **`BSD-3-Clause-Clear`** license.
2. **Official firmware blobs exist in upstream `linux-firmware`** (commit `b50f6f2c307df1b7338fae0122ba8fc37df819e7`):
   - `mediatek/WIFI_MT7902_patch_mcu_1_1_hdr.bin` (ROM patch)
   - `mediatek/WIFI_RAM_CODE_MT7902_1.bin` (WM RAM firmware)
   - `mediatek/BT_RAM_CODE_MT7902_1_1_hdr.bin` (Bluetooth USB controller firmware)
3. **Shortest real path on PureDarwin 2026.12 is `fbsdkpi` + `linuxkpi` + `net80211` (`PDFBSDmt7902.kext`):** Inspecting PureDarwin's `src/Kernel/fbsdkpi/fbsdkpi.cmake` and `src/Kernel/Extensions/PDFBSDiwlwifi/CMakeLists.txt` shows PureDarwin **already ships a full LinuxKPI + `linux_80211` + FreeBSD `net80211` + `pd_wpa.c` wireless stack** that runs upstream Linux `mac80211` PCIe drivers (`iwlwifi`, `rtw89`) directly as PureDarwin kexts with `wifiutil` and Argon menu-bar support. PureDarwin does **not** ship Apple's proprietary `IO80211Family` or `Skywalk`.
4. **What is built & verified here:**
   - A real, portable C99 MT7902 hardware/firmware/WFDMA0/MCU core (`driver-src/mt7902_regs.h`, `mt7902_hw.h`, `mt7902_hw.c`) grounded 100% in `openwrt/mt76` (`BSD-3-Clause-Clear`), verified by 7 host unit test suites with a virtual MT7902 MMIO/WFDMA0 simulator (`test_mt7902.c`, compiled with `gcc -Wall -Wextra -Werror`). Firmware download now follows the Connac2 MCU sequence (`PATCH_SEM_CONTROL`, `PATCH_START_REQ` at `0x900000`, `FW_SCATTER`, `PATCH_FINISH_REQ`, RAM `TARGET_ADDRESS_LEN_REQ`, `FW_START_REQ`) and skips `FW_FEATURE_NON_DL` regions.
   - A native Darwin/XNU IOKit `IOEthernetController` + `IOPCIDevice` kext binding (`driver-src/PDMT7902Controller.hpp/.cpp`, `Info.plist`).
   - A PureDarwin `fbsdkpi` port blueprint (`driver-src/fbsdkpi-port/CMakeLists.txt`, `Info.plist`, `glue.c`) modeled directly after `PDFBSDiwlwifi`.
5. **What is NOT yet done (brutally honest):**
   - No `.kext` binary was linked on this Linux box because a complete Darwin kext sysroot (`Kernel.framework` plus PureDarwin `IOPCIFamily` / `IONetworkingFamily` / `fbsdkpi` headers) is not installed. Set `PUREDARWIN_SRC` and `PUREDARWIN_SDK` when those trees are available.
   - **No real radio association, scanning, or DHCP has been tested on physical Acer Aspire A315-24P hardware yet.** Real hardware testing is required once the kext is built inside PureDarwin's Nix/CMake tree.

---

## 2. Upstream & Community Starter Driver Comparison (Dec 2026)

| Project / Repo | Chipsets | OS / Stack | License | PureDarwin/XNU Compatibility | Assessment |
| --- | --- | --- | --- | --- | --- |
| **[openwrt/mt76](https://github.com/openwrt/mt76)** (`master`, commit `ddead0a7`) & **Mainline Linux 7.1** | MT7902 (`0x7902`), MT7921, MT7922, MT7925 | Linux `mac80211` | **`BSD-3-Clause-Clear`** | **100% license-compatible** | **BEST STARTING POINT.** Official upstream MT7902 support with exact DMA quirks, firmware loaders, and Connac2 MCU path. Directly portable via PureDarwin's `fbsdkpi`+`linuxkpi`+`linux_80211`. |
| **[risqinf/mt7902-driver](https://github.com/risqinf/mt7902-driver)** | MT7902 (`14c3:7902`) | Out-of-tree Linux 6.12-7.0 | BSD/GPL (upstream `mt76` snapshot) | Reference only | Useful verification reference confirming Linux 7.0/7.1 `mt76`/`mt7921` works on real MT7902 laptops (Wi-Fi + BT simultaneous). |
| **[hmtheboy154/mt7902](https://github.com/hmtheboy154/mt7902)** | MT7902 PCIe | Linux backport | Mixed / upstream notes | Superseded by Linux 7.1 | README explicitly recommends using official Kernel 7.1 driver instead. |
| **[watchthelight-labs/mt7925-hackintosh-wifi](https://github.com/watchthelight-labs/mt7925-hackintosh-wifi)** (`WTLWireless`) | MT7925 (`7925`, Connac3) | macOS 15/26 OpenCore kext | **`ISC`** | **License-compatible**, wrong silicon (Connac3) | Great reference for IOKit/Darwin PCIe DMA + firmware loading idioms from `mt76`, though MT7925 is Connac3 (different ring/header format from MT7902 Connac2) and its native Wi-Fi menu relies on macOS's proprietary IO80211/Skywalk. |
| **[laobamac/SimpleMtkWlan](https://github.com/laobamac/SimpleMtkWlan)** & **[eiyuumiru/SimpleMtkWlan](https://github.com/eiyuumiru/SimpleMtkWlan)** | MT7921, MT7922 (Connac2) | macOS kext (`IOEthernetController` / `AirportMtkWlan`) | **`GPL-2.0`** | **Incompatible with PureDarwin's non-GPL kernel policy** | Useful only as architectural proof that Connac2 (`mt7921`/`mt7922`) works on XNU; do not copy GPLv2 code into PureDarwin kernel extensions. |
| **[yusufcanyavic/YYavicWiFi](https://github.com/yusufcanyavic/YYavicWiFi)** | MT7922 (RZ616) | macOS 15/26 kext | **`GPL-3.0`** | **Incompatible** (GPLv3 cannot link with APSL/XNU) | Do not copy code into PureDarwin. |
| **FreeBSD / OpenBSD** | No native MT7902 yet | FreeBSD `linuxkpi` / `net80211` | BSD/ISC | N/A | FreeBSD's 2026 Wi-Fi roadmap focuses on `iwlwifi`/`rtw88`/`rtw89` via `linuxkpi`; no native FreeBSD/OpenBSD `mt7902` driver merged as of Dec 2026. |

---

## 3. MT7902 Hardware & Firmware Details (Verified from `openwrt/mt76`)

### 3.1 Firmware Files (`linux-firmware`, `mediatek/`)
Source: `https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/tree/mediatek` (commit `b50f6f2c307df1b7338fae0122ba8fc37df819e7`) and `openwrt/mt76/mt792x.h` lines 58 & 66:
- **ROM Patch:** `mediatek/WIFI_MT7902_patch_mcu_1_1_hdr.bin` (Connac2 big-endian `mt76_connac2_patch_hdr` + `mt76_connac2_patch_sec` table)
- **WM RAM Firmware:** `mediatek/WIFI_RAM_CODE_MT7902_1.bin` (Connac2 little-endian trailer `mt76_connac2_fw_trailer` + `mt76_connac2_fw_region` array at EOF)
- **Bluetooth Firmware (separate USB interface):** `mediatek/BT_RAM_CODE_MT7902_1_1_hdr.bin`
- **PureDarwin install path:** `/Library/Firmware/mediatek/` (matching PureDarwin's `/Library/Firmware/iwlwifi/` convention in `flake.nix` line 2650).

### 3.2 Critical MT7902 Hardware Quirks (vs MT7921/MT7922)
Verified from `openwrt/mt76/mt7921/pci.c` lines 203-215 and `mt7921/mt7921.h` lines 17-138:
- **Chip ID detection:** Read `MT_HW_CHIPID` (`0x70010200`) through the L1 dynamic remap register `MT_HIF_REMAP_L1` (`0xfe24c`, window at BAR0 `0x40000`). Returns `0x7902`.
- **MCU-WM TX Queue Index:** Uses **TXQ `15`** (`MT7902_TXQ_MCU_WM = 15`), **NOT** index `17` used by MT7921/MT7922.
- **FWDL TX Queue Index:** TXQ `16` (`MT7921_TXQ_FWDL = 16`, 128 descriptors).
- **Data Band0 TX Queue:** TXQ `0` (2048 descriptors, `MT_WFDMA0_TX_RING0_EXT_CTRL = 0x4`).
- **RX Ring 0 (MCU Event + TX-Done shared):** Size **`512`** (`MT7902_RX_MCU_RING_SIZE = 512`), **NOT** `8`.
- **No MCU_WA RX ring:** `has_mcu_wa = false` on MT7902 (do not allocate WFDMA0 `0x540` ring).
- **DMA Mask:** 32-bit physical DMA mask (`DMA_BIT_MASK(32)` in `mt7921_pci_probe`).
- **Ownership Handshake:** Driver claims hardware via `MT_CONN_ON_LPCTL` (`0x7c060010`, fixed BAR0 offset `0xe0010`), writing `PCIE_LPCR_HOST_CLR_OWN` (`BIT(1)`) and polling until `PCIE_LPCR_HOST_OWN_SYNC` (`BIT(2)`) clears.
- **Firmware Ready Poll:** Poll `MT_CONN_ON_MISC` (`0x7c0600f0`, fixed BAR0 offset `0xe00f0`) until `MT_TOP_MISC2_FW_N9_RDY` (`0x3`) is set.

---

## 4. PureDarwin 2026.12 Kernel & SDK Findings

1. **Kernel Version:** Darwin 25.5.0 / XNU 12377 (`PureDarwin/PureDarwin` commit `4edd63a20f65ca941233ee7cd4da01fe5e4f0953`).
2. **What is in a PureDarwin 2026.12 extracted SDK (`OPENMAC_SDK` / `PUREDARWIN_SDK`):**
   - Core `Kernel.framework/Versions/A/Headers/IOKit/` (`IOService.h`, `IOBufferMemoryDescriptor.h`, `IOInterruptEventSource.h`, `IOWorkLoop.h`, `IODMACommand.h`, etc.).
   - **Missing from extracted SDK:** `IOKit/pci/IOPCIDevice.h` (lives in PureDarwin source at `src/Kernel/Extensions/IOPCIFamily/include`) and `IOKit/network/IOEthernetController.h` (lives in `src/Kernel/Extensions/IONetworkingFamily`).
   - **Absent by design on PureDarwin:** Apple's proprietary `IO80211Family` and `Skywalk`.
3. **How PureDarwin actually runs Wi-Fi drivers (`src/Kernel/fbsdkpi/fbsdkpi.cmake`):**
   - PureDarwin provides `fbsdkpi` + `linuxkpi` + `FBSDKPI_LINUXKPI_WLAN_SOURCES` (`linux_80211.c`, `linux_80211_macops.c`, `linux_netdev.c`, `linux_skbuff.c`) + `pd_lkpi_wlan.c` / `pd_lkpi_wlanctl.c` / `pd_wpa.c` + FreeBSD `net80211`.
   - `PDFBSDiwlwifi.kext` compiles upstream Linux `iwlwifi` directly against `fbsdkpi` via `add_fbsdkpi_driver()`, exposing a native Wi-Fi interface to `/usr/sbin/wifiutil`, `configd`, DHCP, and the Argon desktop Wi-Fi menu.

### Porting Architecture Comparison

| Approach | Pros | Cons | Verdict |
| --- | --- | --- | --- |
| **Path A: `PDFBSDmt7902.kext` via `fbsdkpi` + `linuxkpi` + `net80211`** (`driver-src/fbsdkpi-port/`) | Reuses entire battle-tested `BSD-3-Clause-Clear` `openwrt/mt76` (`mt7921e`/`0x7902`) + PureDarwin's existing `linux_80211` + `net80211` + `pd_wpa.c` + `wifiutil` + Argon menu bar. | Requires compiling inside PureDarwin's Nix/CMake source tree and shimming any missing `linuxkpi` helpers (`page_pool`, `devm_*`, `cfg80211`/`mac80211` callbacks not yet hit by `iwlwifi`/`rtw89`). | **SHORTEST REAL PATH to working WPA2/802.11ax Wi-Fi on Acer A315-24P.** |
| **Path B: Native IOKit `PDMT7902Controller` (`IOEthernetController`)** (`driver-src/PDMT7902Controller.*`) | Zero LinuxKPI dependency; clean, host-testable C99 hardware core (`mt7902_hw.c`); ideal for early BAR0 / WFDMA0 / firmware bring-up and register debugging. | `IOEthernetController` has no 802.11 management/WPA2 stack — requires either wiring `net80211` or a userland `wpa_supplicant` control channel. | **Best for hardware bring-up & unit-tested core; pair with Path A for full Wi-Fi.** |

---

## 5. Acer Aspire A315-24P Hardware Testing Plan

1. **Build inside PureDarwin source tree (commit `4edd63a`):**
   - Place `driver-src/fbsdkpi-port/` + `openwrt/mt76` (`ddead0a7`) into `src/Kernel/Extensions/PDFBSDmt7902/` and add `PDFBSDmt7902.kext` to `auxKexts` in `flake.nix`.
   - Copy `WIFI_MT7902_patch_mcu_1_1_hdr.bin` and `WIFI_RAM_CODE_MT7902_1.bin` from `linux-firmware` into `/Library/Firmware/mediatek/` inside the ext4 root image.
   - Build via `nix build .#image-acer` (or compile `PDMT7902Controller` with `build-mt7902.sh` when `PUREDARWIN_SRC` and Darwin `clang++` are available).
2. **Boot on physical Acer Aspire A315-24P (UEFI, Secure Boot off) with `pd_wlan_debug=1`:**
   - Run `pd-radio-check` and verify PCI `14c3:7902` matches `PDFBSDmt7902` / `PDMT7902Controller`.
   - Inspect `dmesg` / kernel log for: BAR0 map, `MT_HW_CHIPID == 0x7902`, `drv_own` success, ROM patch + RAM firmware download completion on TXQ 16, and `MT_TOP_MISC2_FW_N9_RDY`.
   - Run `/usr/sbin/wifiutil scan`, join a WPA2 test AP, verify DHCP lease and ping.

---

## 6. Real `PDFBSDmt7902.kext` Build & Firmware Staging Verification (Dec 23, 2026)

Following owner approval, we fetched PureDarwin `4edd63a20f65ca941233ee7cd4da01fe5e4f0953` (sparse kernel/fbsdkpi/IO80211Family/IOPCIFamily/IONetworkingFamily checkout), `openwrt/mt76` `ddead0a725dee429bfd4a07be0402c880325ae27`, and official `linux-firmware` `b50f6f2c307df1b7338fae0122ba8fc37df819e7` blobs, and compiled/linked the real `x86_64` Mach-O kext using `clang-19`, `clang++-19`, and `ld64.lld-19`:

- **Built Kext Binary (historical local build, not in git):** `PDFBSDmt7902.kext/Contents/MacOS/PDFBSDmt7902`
  - Format: `Mach-O 64-bit x86_64 MH_BUNDLE` (`NOUNDEFS DYLDLINK TWOLEVEL`, matching PureDarwin `cmake/kext.cmake`)
  - Size: `459,408` bytes | SHA-256: `9609ccf218d08604715160c0ebbff59d2f7477f5b72bd44b77c47f1cb43c14fc`
  - Sources compiled: **26 upstream `openwrt/mt76` files** (`mmio.c`, `util.c`, `dma.c`, `mac80211.c`, `eeprom.c`, `tx.c`, `agg-rx.c`, `mcu.c`, `pci.c`, `scan.c`, `channel.c`, `mt76_connac_mcu.c`, `mt76_connac_mac.c`, `mt76_connac3_mac.c`, `mt792x_core.c`, `mt792x_mac.c`, `mt792x_dma.c`, `mt792x_acpi_sar.c`, `mt7921/pci.c`, `mt7921/pci_mac.c`, `mt7921/pci_mcu.c`, `mt7921/init.c`, `mt7921/main.c`, `mt7921/mac.c`, `mt7921/mcu.c`, `mt7921/regd.c`) — **100% verified `SPDX-License-Identifier: BSD-3-Clause-Clear` (zero GPL files)** — plus PureDarwin's real `PDFBSDEthernet.cpp`, `PDFBSDWlan.cpp` (`IO80211Controller` / `apple80211Request`), `pd_fbsd_driver_record.c`, `glue.c`, and `kmod_info.c`.
  - Minimal reproducible patch saved to `out/patches/mt76-puredarwin.patch`.
  - **Symbol Audit (`llvm-nm-19 -u`):** `0` unresolved `mt76`/`mt792x` symbols; all `648` dynamic imports are standard XNU/IOKit C++ vtables/methods (`IO80211Controller`, `IOPCIDevice`, `IONetworkInterface`), PureDarwin `fbsdkpi`/`linuxkpi` KPI symbols (`org.puredarwin.kpi.freebsd`, `org.puredarwin.kpi.linux`), and standard XNU KPI C functions (note: `__cxa_atexit` appears once from IOKit C++ static initialization, satisfied by XNU's `libkmod`/kernel runtime).
- **Staged Official Firmware (`out/Library/Firmware/mediatek/`):**
  - `WIFI_MT7902_patch_mcu_1_1_hdr.bin` — `119,328` bytes | SHA-256 `d73ba9e982f781221a2b9f10c42031f20a9dce046929fc0d55c791a417efe30a` (parsed cleanly by `mt7902_parse_rom_patch`: `ALPS`, `hw_sw_ver=0x8a108a10`, 1 AES region `0x00900000`, 119,168 bytes)
  - `WIFI_RAM_CODE_MT7902_1.bin` — `716,944` bytes | SHA-256 `b5958ac72c71fb8405e080f52d378d02b484812b9f1010c8843727056bbfc998` (parsed cleanly by `mt7902_parse_ram_fw`: 4 regions, `override=0x00918400`)
  - `BT_RAM_CODE_MT7902_1_1_hdr.bin` — `509,320` bytes | SHA-256 `4f53b5e02fbd933172e18caf952bda410a877eaad00561781528cb4aff58dc38`
- **Manifest:** `compatibility/0.14/hardware/mt7902/manifest-mt7902.json`.
- **Honest Remaining Blocker:** Real AuxKC linking (`kc-builder` inside a PureDarwin image build) and **physical Acer Aspire A315-24P laptop testing** (probe, live firmware download, `wifiutil scan`, WPA2 association, DHCP) have NOT been executed yet because this box has no physical MT7902 PCIe hardware.

---

## 7. Continuation (December 24, 2026)

- Connac2 MCU firmware download is implemented in the portable core and covered by the simulated bring-up test.
- Official linux-firmware blobs were re-fetched locally (not committed) and parsed: patch 119328 bytes, WM 716944 bytes with 3 downloadable regions + 1 `FW_FEATURE_NON_DL` region, BT 509320 bytes with `ALPS` header.
- Bluetooth USB ID for the Acer combo is `13d3:3594`. Firmware upload for BT is still unimplemented.
- Host tests: 7/7. Physical association remains unverified.
