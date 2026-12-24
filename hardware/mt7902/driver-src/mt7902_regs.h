/* SPDX-License-Identifier: BSD-3-Clause-Clear */
/*
 * MediaTek MT7902 (PCI 14c3:7902, Filogic 310 / Connac2) Register & Constant Definitions
 *
 * Register offsets, bitfields, fixed BAR0 remap table, WFDMA0 ring layout,
 * and MT7902-specific quirks are derived directly from upstream openwrt/mt76:
 *   Repository: https://github.com/openwrt/mt76
 *   Commit:     ddead0a725dee429bfd4a07be0402c880325ae27 (master, Dec 2026)
 *   License:    BSD-3-Clause-Clear (Copyright (C) 2020-2023 MediaTek Inc., 2016 Felix Fietkau)
 *   Source files:
 *     - mt7921/pci.c        (PCI IDs, fixed_map[], mt7921_dma_init() MT7902 layout)
 *     - mt7921/mt7921.h     (MT7902_TXQ_MCU_WM, MT7902_RX_MCU_RING_SIZE, ring sizes)
 *     - mt7921/regs.h       (MT_WFDMA0_HOST_INT_ENA, MT_RX_DATA_RING_BASE, MT_HIF_REMAP_L1, MT_PCIE_MAC_*)
 *     - mt792x.h            (MT7902_FIRMWARE_WM, MT7902_ROM_PATCH)
 *     - mt792x_regs.h       (MT_WFDMA0_*, MT_HW_CHIPID, MT_CONN_ON_LPCTL, MT_CONN_ON_MISC)
 *     - mt76_connac_mcu.h   (MCU_CMD_*, MCU_PQ_ID, MCU_PKT_ID, patch/fw header structs)
 *     - dma.h               (struct mt76_desc, MT_DMA_CTL_*)
 *     - mt76.h              (struct mt76_queue_regs)
 */

#ifndef PD_MT7902_REGS_H
#define PD_MT7902_REGS_H

#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>

#define MT_BIT(n)               (1U << (n))
#define MT_GENMASK(h, l)        (((~0U) - (1U << (l)) + 1U) & (~0U >> (31U - (h))))

/* PCI Identification (mt7921/pci.c + Acer Aspire A315-24P hardware probe #1e84221951) */
#define PCI_VENDOR_ID_MEDIATEK          0x14c3U
#define PCI_DEVICE_ID_MT7902            0x7902U
#define PCI_SUBVENDOR_ID_AZUREWAVE      0x1a3bU
#define PCI_SUBDEVICE_ID_ACER_A315_24P  0x5524U
#define PCI_CLASS_NETWORK_OTHER         0x028000U

/* Firmware paths (upstream linux-firmware mediatek/, mt792x.h lines 58 & 66) */
#define MT7902_ROM_PATCH_REL            "mediatek/WIFI_MT7902_patch_mcu_1_1_hdr.bin"
#define MT7902_FIRMWARE_WM_REL          "mediatek/WIFI_RAM_CODE_MT7902_1.bin"
#define MT7902_BT_FIRMWARE_REL          "mediatek/BT_RAM_CODE_MT7902_1_1_hdr.bin"
#define PD_MT7902_FW_DIR                "/Library/Firmware/mediatek"

/* Chip identification registers (mt792x_regs.h lines 428-430, accessed via L1 remap) */
#define MT_HW_BOUND                     0x70010020U
#define MT_HW_CHIPID                    0x70010200U
#define MT_HW_REV                       0x70010204U
#define MT_CHIP_ID_MT7902               0x7902U

/* Infrastructure / L1 remap (mt7921/regs.h lines 67-75) */
#define MT_INFRA_CFG_BASE               0xfe000U
#define MT_INFRA(ofs)                   (MT_INFRA_CFG_BASE + (ofs))
#define MT_HIF_REMAP_L1                 MT_INFRA(0x24cU)
#define MT_HIF_REMAP_L1_MASK            MT_GENMASK(15, 0)
#define MT_HIF_REMAP_L1_OFFSET          MT_GENMASK(15, 0)
#define MT_HIF_REMAP_L1_BASE            MT_GENMASK(31, 16)
#define MT_HIF_REMAP_BASE_L1            0x40000U

/* PCIe MAC registers (mt7921/regs.h lines 86-90) */
#define MT_PCIE_MAC_BASE                0x10000U
#define MT_PCIE_MAC(ofs)                (MT_PCIE_MAC_BASE + (ofs))
#define MT_PCIE_MAC_INT_ENABLE          MT_PCIE_MAC(0x188U)
#define MT_PCIE_MAC_PM                  MT_PCIE_MAC(0x194U)
#define MT_PCIE_MAC_PM_L0S_DIS          MT_BIT(8)

/* Connac2 power / ownership / firmware status (mt792x_regs.h lines 498-509) */
#define MT_CONN_STATUS                  0x7c053c10U
#define MT_WIFI_PATCH_DL_STATE          MT_BIT(0)

#define MT_CONN_ON_LPCTL                0x7c060010U
#define PCIE_LPCR_HOST_SET_OWN          MT_BIT(0)
#define PCIE_LPCR_HOST_CLR_OWN          MT_BIT(1)
#define PCIE_LPCR_HOST_OWN_SYNC         MT_BIT(2)

#define MT_CONN_ON_MISC                 0x7c0600f0U
#define MT_TOP_MISC2_FW_PWR_ON          MT_BIT(0)
#define MT_TOP_MISC2_FW_N9_ON           MT_BIT(1)
#define MT_TOP_MISC2_FW_N9_RDY          MT_GENMASK(1, 0)

#define MT_WFSYS_SW_RST_B               0x18000140U
#define WFSYS_SW_RST_B                  MT_BIT(0)

/* WFDMA0 registers (mt792x_regs.h lines 261-385 & mt7921/regs.h lines 33-65) */
#define MT_WFDMA0_BASE                  0xd4000U
#define MT_WFDMA0(ofs)                  (MT_WFDMA0_BASE + (ofs))

#define MT_WFDMA0_RST                   MT_WFDMA0(0x100U)
#define MT_WFDMA0_RST_LOGIC_RST         MT_BIT(4)
#define MT_WFDMA0_RST_DMASHDL_ALL_RST   MT_BIT(5)

#define MT_MCU_CMD                      MT_WFDMA0(0x1f0U)
#define MT_MCU_CMD_WAKE_RX_PCIE         MT_BIT(0)
#define MT_MCU_CMD_STOP_DMA_FW_RELOAD   MT_BIT(1)
#define MT_MCU_CMD_STOP_DMA             MT_BIT(2)
#define MT_MCU_CMD_RESET_DONE           MT_BIT(3)
#define MT_MCU_CMD_RECOVERY_DONE        MT_BIT(4)
#define MT_MCU_CMD_NORMAL_STATE         MT_BIT(5)

#define MT_MCU2HOST_SW_INT_ENA          MT_WFDMA0(0x1f4U)
#define MT_WFDMA0_HOST_INT_STA          MT_WFDMA0(0x200U)
#define MT_WFDMA0_HOST_INT_ENA          MT_WFDMA0(0x204U)

#define HOST_RX_DONE_INT_ENA0           MT_BIT(0)   /* RX Ring 0: MCU events (+ TX-done on MT7902) */
#define HOST_RX_DONE_INT_ENA2           MT_BIT(2)   /* RX Ring 2: RX data */
#define HOST_TX_DONE_INT_ENA0           MT_BIT(4)   /* TX Ring 0: Band0 data */
#define HOST_RX_DONE_INT_ENA4           MT_BIT(22)  /* RX Ring 4: MCU WA (unused on MT7902) */
#define HOST_TX_DONE_INT_ENA16          MT_BIT(26)  /* TX Ring 16: FWDL */
#define HOST_TX_DONE_INT_ENA17          MT_BIT(27)  /* TX Ring 17: MCU WM (MT7921/22) */
#define MCU2HOST_SW_INT_ENA             MT_BIT(29)

#define MT_INT_RX_DONE_WM               HOST_RX_DONE_INT_ENA0
#define MT_INT_RX_DONE_DATA             HOST_RX_DONE_INT_ENA2
#define MT_INT_RX_DONE_WM2              HOST_RX_DONE_INT_ENA4
#define MT_INT_RX_DONE_MT7902           (MT_INT_RX_DONE_WM | MT_INT_RX_DONE_DATA)
#define MT_INT_TX_DONE_BAND0            HOST_TX_DONE_INT_ENA0
#define MT_INT_TX_DONE_FWDL             HOST_TX_DONE_INT_ENA16
#define MT_INT_TX_DONE_MCU_WM           HOST_TX_DONE_INT_ENA17
#define MT_INT_MCU_CMD                  MCU2HOST_SW_INT_ENA

#define MT_WFDMA0_GLO_CFG               MT_WFDMA0(0x208U)
#define MT_WFDMA0_GLO_CFG_TX_DMA_EN     MT_BIT(0)
#define MT_WFDMA0_GLO_CFG_TX_DMA_BUSY   MT_BIT(1)
#define MT_WFDMA0_GLO_CFG_RX_DMA_EN     MT_BIT(2)
#define MT_WFDMA0_GLO_CFG_RX_DMA_BUSY   MT_BIT(3)
#define MT_WFDMA0_GLO_CFG_TX_WB_DDONE   MT_BIT(6)
#define MT_WFDMA0_GLO_CFG_FW_DWLD_BYPASS_DMASHDL MT_BIT(9)
#define MT_WFDMA0_GLO_CFG_FIFO_LITTLE_ENDIAN MT_BIT(12)
#define MT_WFDMA0_GLO_CFG_RX_WB_DDONE   MT_BIT(13)
#define MT_WFDMA0_GLO_CFG_CSR_DISP_BASE_PTR_CHAIN_EN MT_BIT(15)
#define MT_WFDMA0_GLO_CFG_OMIT_RX_INFO_PFET2 MT_BIT(21)
#define MT_WFDMA0_GLO_CFG_OMIT_RX_INFO  MT_BIT(27)
#define MT_WFDMA0_GLO_CFG_OMIT_TX_INFO  MT_BIT(28)
#define MT_WFDMA0_GLO_CFG_CLK_GAT_DIS   MT_BIT(30)

#define MT_WFDMA0_RST_DTX_PTR           MT_WFDMA0(0x20cU)
#define MT_WFDMA0_RST_DRX_PTR           MT_WFDMA0(0x280U)

/* Ring register bases (each ring occupies 0x10 bytes: desc_base, ring_size, cpu_idx, dma_idx) */
#define MT_RING_SIZE_STRIDE             0x10U
#define MT_TX_RING_BASE                 MT_WFDMA0(0x300U)
#define MT_RX_EVENT_RING_BASE           MT_WFDMA0(0x500U)
#define MT_RX_DATA_RING_BASE            MT_WFDMA0(0x520U)

#define MT_WFDMA0_TX_RING0_EXT_CTRL     MT_WFDMA0(0x600U)
#define MT_WFDMA0_TX_RING15_EXT_CTRL    MT_WFDMA0(0x63cU)
#define MT_WFDMA0_TX_RING16_EXT_CTRL    MT_WFDMA0(0x640U)
#define MT_WFDMA0_RX_RING0_EXT_CTRL     MT_WFDMA0(0x680U)

/* MT7902-specific ring indices & sizes (mt7921/mt7921.h lines 17-26 & 117-133, mt7921/pci.c lines 205-215) */
#define MT7902_TXQ_BAND0                0U
#define MT7902_TXQ_MCU_WM               15U   /* MT7902 quirk: 15 instead of MT7921's 17 */
#define MT7902_TXQ_FWDL                 16U

#define MT7902_RXQ_MCU_WM               0U    /* Shared RX Event + TX Done Event ring on MT7902 */
#define MT7902_RXQ_BAND0                0U    /* Relative to MT_RX_DATA_RING_BASE (WFDMA RX Ring 2) */

#define MT7902_TX_RING_SIZE             2048U
#define MT7902_TX_MCU_RING_SIZE         256U
#define MT7902_TX_FWDL_RING_SIZE        128U
#define MT7902_RX_MCU_RING_SIZE         512U  /* MT7902 quirk: 512 instead of MT7921's 8 */
#define MT7902_RX_DATA_RING_SIZE        1536U
#define MT7902_RX_BUF_SIZE              2048U

/* WFDMA descriptor control flags (openwrt/mt76 dma.h lines 13-25) */
#define MT_DMA_CTL_SD_LEN1              MT_GENMASK(13, 0)
#define MT_DMA_CTL_LAST_SEC1            MT_BIT(14)
#define MT_DMA_CTL_SD_LEN0              MT_GENMASK(29, 16)
#define MT_DMA_CTL_SD_LEN0_SHIFT        16U
#define MT_DMA_CTL_LAST_SEC0            MT_BIT(30)
#define MT_DMA_CTL_DMA_DONE             MT_BIT(31)

/* Firmware & MCU constants (openwrt/mt76 mt76_connac_mcu.h) */
#define MCU_PQ_ID(p, q)                 ((uint16_t)(((uint32_t)(p) << 15) | ((uint32_t)(q) << 10)))
#define MCU_PKT_ID                      0xa0U
#define MT_TX_MCU_PORT_RX_Q0            0x2000U /* MCU_PQ_ID(0, 8) -> port 0, queue 8 (FWDL/MCU) */
#define MT_MCU_FWDL_CHUNK_SIZE          4096U

#define MCU_CMD_TARGET_ADDRESS_LEN_REQ  0x01U
#define MCU_CMD_FW_START_REQ            0x02U
#define MCU_CMD_PATCH_START_REQ         0x05U
#define MCU_CMD_PATCH_FINISH_REQ        0x07U
#define MCU_CMD_PATCH_SEM_CONTROL       0x10U
#define MCU_CMD_FW_SCATTER              0xeeU

#define PATCH_SEM_RELEASE               0U
#define PATCH_SEM_GET                   1U
#define PATCH_NOT_DL_SEM_FAIL           0U
#define PATCH_IS_DL                     1U
#define PATCH_NOT_DL_SEM_SUCCESS        2U

#define PATCH_SEC_TYPE_MASK             0x0000ffffU
#define PATCH_SEC_TYPE_INFO             0x00000002U
#define PATCH_SEC_ENC_TYPE_MASK         0xff000000U
#define PATCH_SEC_ENC_TYPE_SHIFT        24U
#define PATCH_SEC_ENC_TYPE_PLAIN        0x00U
#define PATCH_SEC_ENC_TYPE_AES          0x01U
#define PATCH_SEC_ENC_TYPE_SCRAMBLE     0x02U

#define DL_MODE_ENCRYPT                 MT_BIT(0)
#define DL_MODE_KEY_IDX_SHIFT           1U
#define DL_MODE_KEY_IDX_MASK            MT_GENMASK(2, 1)
#define DL_MODE_RESET_SEC_IV            MT_BIT(3)
#define DL_MODE_WORKING_PDA_CR4         MT_BIT(4)
#define DL_MODE_VALID_RAM_ENTRY         MT_BIT(5)
#define DL_MODE_NEED_RSP                MT_BIT(31)

#define FW_FEATURE_SET_ENCRYPT          MT_BIT(0)
#define FW_FEATURE_SET_KEY_IDX_MASK     MT_GENMASK(2, 1)
#define FW_FEATURE_ENCRY_MODE           MT_BIT(4)
#define FW_FEATURE_OVERRIDE_ADDR        MT_BIT(5)
#define FW_FEATURE_NON_DL               MT_BIT(6)

#define FW_START_OVERRIDE               MT_BIT(0)

#define MCU_PATCH_ADDRESS_CONNAC2       0x00900000U
#define PATCH_REL_SEM_SUCCESS           3U

/* Bluetooth combo (Acer A315-24P probe 64dddef2fa: USB 13d3:3594) */
#define USB_VENDOR_ID_IMC               0x13d3U
#define USB_PRODUCT_ID_MT7902_BT        0x3594U
#define MT7902_BT_FW_MIN_BYTES          1024U

/* Hardware structures (packed, wire-format) */
struct mt76_desc {
    uint32_t buf0;
    uint32_t ctrl;
    uint32_t buf1;
    uint32_t info;
} __attribute__((packed, aligned(4)));

struct mt76_queue_regs {
    uint32_t desc_base;
    uint32_t ring_size;
    uint32_t cpu_idx;
    uint32_t dma_idx;
} __attribute__((packed, aligned(4)));

/* Connac2 MCU TX descriptor (mt76_connac_mcu.h lines 55-71) */
struct mt76_connac2_mcu_txd {
    uint32_t txd[8];
    uint16_t len;
    uint16_t pq_id;
    uint8_t  cid;
    uint8_t  pkt_type;
    uint8_t  set_query;
    uint8_t  seq;
    uint8_t  uc_d2b0_rev;
    uint8_t  ext_cid;
    uint8_t  s2d_index;
    uint8_t  ext_cid_ack;
    uint32_t rsv[5];
} __attribute__((packed, aligned(4)));

/* Connac2 ROM patch header & section descriptor (big-endian on disk, mt76_connac_mcu.h lines 147-178) */
struct mt76_connac2_patch_hdr {
    char     build_date[16];
    char     platform[4];
    uint32_t hw_sw_ver;
    uint32_t patch_ver;
    uint16_t checksum;
    uint16_t rsv;
    struct {
        uint32_t patch_ver;
        uint32_t subsys;
        uint32_t feature;
        uint32_t n_region;
        uint32_t crc;
        uint32_t rsv[11];
    } desc;
} __attribute__((packed));

struct mt76_connac2_patch_sec {
    uint32_t type;
    uint32_t offs;
    uint32_t size;
    union {
        uint32_t spec[13];
        struct {
            uint32_t addr;
            uint32_t len;
            uint32_t sec_key_idx;
            uint32_t align_len;
            uint32_t rsv[9];
        } info;
    };
} __attribute__((packed));

/* Connac2 MCU RX descriptor (mt76_connac_mcu.h). Event payload follows tlv. */
struct mt76_connac2_mcu_rxd {
    uint32_t rxd[6];
    uint16_t len;
    uint16_t pkt_type_id;
    uint8_t  eid;
    uint8_t  seq;
    uint8_t  option;
    uint8_t  rsv;
    uint8_t  ext_eid;
    uint8_t  rsv1[2];
    uint8_t  s2d_index;
} __attribute__((packed, aligned(4)));

/* Connac2 RAM firmware trailer & region header (little-endian on disk, mt76_connac_mcu.h lines 180-204) */
struct mt76_connac2_fw_trailer {
    uint8_t  chip_id;
    uint8_t  eco_code;
    uint8_t  n_region;
    uint8_t  format_ver;
    uint8_t  format_flag;
    uint8_t  rsv[2];
    char     fw_ver[10];
    char     build_date[15];
    uint32_t crc;
} __attribute__((packed));

struct mt76_connac2_fw_region {
    uint32_t decomp_crc;
    uint32_t decomp_len;
    uint32_t decomp_blk_sz;
    uint8_t  rsv[4];
    uint32_t addr;
    uint32_t len;
    uint8_t  feature_set;
    uint8_t  type;
    uint8_t  rsv1[14];
} __attribute__((packed));

#endif /* PD_MT7902_REGS_H */
