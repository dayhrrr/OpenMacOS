/* SPDX-License-Identifier: BSD-3-Clause-Clear */
/*
 * Portable MediaTek MT7902 Hardware Core (PCIe BAR0 remap, WFDMA0, Firmware & MCU)
 * Shared by both the PureDarwin/XNU IOKit driver and host unit tests.
 */

#ifndef PD_MT7902_HW_H
#define PD_MT7902_HW_H

#include "mt7902_regs.h"

#ifdef __cplusplus
extern "C" {
#endif

#define MT7902_MAX_FW_REGIONS  16U

typedef enum {
    MT7902_OK = 0,
    MT7902_ERR_INVAL = -1,
    MT7902_ERR_CHIP_ID = -2,
    MT7902_ERR_TIMEOUT = -3,
    MT7902_ERR_RING_FULL = -4,
    MT7902_ERR_FW_FORMAT = -5,
    MT7902_ERR_FW_BOUNDS = -6,
    MT7902_ERR_NO_MEM = -7,
    MT7902_ERR_UNMAPPED_ADDR = -8,
    MT7902_ERR_MCU = -9,
    MT7902_ERR_NO_FW = -10,
} mt7902_status_t;

struct mt7902_bus_ops {
    uint32_t (*rr)(void *ctx, uint32_t bar_offset);
    void     (*wr)(void *ctx, uint32_t bar_offset, uint32_t val);
    void     (*udelay)(void *ctx, uint32_t usec);
    /* Optional: translate a 32-bit DMA address to a CPU pointer (host tests / kext). */
    void    *(*dma_ptr)(void *ctx, uint32_t dma_addr, uint32_t len);
};

struct mt7902_ring {
    uint32_t         reg_base;     /* BAR0 offset of struct mt76_queue_regs */
    uint32_t         hw_idx;       /* WFDMA ring index */
    uint32_t         ndesc;        /* Number of descriptors (power of 2 or ring size) */
    uint32_t         head;         /* CPU index (next slot to produce) */
    uint32_t         tail;         /* Reap index (next slot to complete) */
    uint32_t         queued;       /* Outstanding entries */
    uint64_t         desc_dma;     /* Physical DMA address of desc[] */
    struct mt76_desc *desc;        /* CPU-accessible descriptor array */
};

struct mt7902_patch_section_info {
    uint32_t file_offset;
    uint32_t target_addr;
    uint32_t len;
    uint32_t dl_mode;
};

struct mt7902_patch_parsed {
    char     build_date[17];
    char     platform[5];
    uint32_t hw_sw_ver;
    uint32_t patch_ver;
    uint32_t n_regions;
    struct mt7902_patch_section_info regions[MT7902_MAX_FW_REGIONS];
};

struct mt7902_fw_region_info {
    uint32_t file_offset;
    uint32_t target_addr;
    uint32_t len;
    uint32_t dl_mode;
    uint8_t  type;
    uint8_t  feature_set;
    bool     override_addr;
    bool     non_dl;
};

struct mt7902_fw_parsed {
    uint8_t  chip_id;
    uint8_t  eco_code;
    uint8_t  format_ver;
    char     fw_ver[11];
    char     build_date[16];
    uint32_t n_regions;
    uint32_t override_addr;
    bool     has_override_addr;
    struct mt7902_fw_region_info regions[MT7902_MAX_FW_REGIONS];
};

struct mt7902_dma_layout {
    uint8_t  mcu_wm_txq;
    uint8_t  fwdl_txq;
    uint8_t  band0_txq;
    uint16_t mcu_rx_ring_size;
    bool     has_mcu_wa;
};

struct mt7902_dev {
    struct mt7902_bus_ops bus;
    void                 *bus_ctx;

    uint32_t              chip_id;
    uint32_t              hw_rev;
    uint32_t              l1_base_cached;
    bool                  l1_base_valid;
    uint8_t               mcu_seq;
    bool                  drv_owned;
    bool                  dma_enabled;
    bool                  fw_ready;

    struct mt7902_dma_layout layout;
    struct mt7902_ring    tx_band0;
    struct mt7902_ring    tx_mcu_wm;
    struct mt7902_ring    tx_fwdl;
    struct mt7902_ring    rx_mcu;
    struct mt7902_ring    rx_data;

    uint8_t              *mcu_tx_buf;
    uint32_t              mcu_tx_dma;
    uint32_t              mcu_tx_cap;
    uint8_t              *rx_mcu_buf;
    uint32_t              rx_mcu_dma;
    uint32_t              rx_mcu_buf_len;
    uint32_t              last_mcu_status;
};

struct mt7902_fw_bundle {
    uint8_t *patch;
    size_t   patch_len;
    uint8_t *wm;
    size_t   wm_len;
    uint8_t *bt;
    size_t   bt_len;
};

/* PCI matching helper */
bool mt7902_pci_match(uint16_t vendor_id, uint16_t device_id);
bool mt7902_is_acer_a315_24p(uint16_t subvendor_id, uint16_t subdevice_id);

/* Connac2 register translation & MMIO access */
mt7902_status_t mt7902_reg_translate(struct mt7902_dev *dev, uint32_t addr, uint32_t *bar_ofs);
uint32_t        mt7902_rr(struct mt7902_dev *dev, uint32_t addr);
void            mt7902_wr(struct mt7902_dev *dev, uint32_t addr, uint32_t val);
uint32_t        mt7902_rmw(struct mt7902_dev *dev, uint32_t addr, uint32_t mask, uint32_t val);

/* Driver/Firmware ownership handshake (MT_CONN_ON_LPCTL) */
mt7902_status_t mt7902_drv_own(struct mt7902_dev *dev, uint32_t max_polls);
mt7902_status_t mt7902_fw_own(struct mt7902_dev *dev);

/* WFDMA0 ring management */
void            mt7902_get_dma_layout(uint32_t chip_id, struct mt7902_dma_layout *out);
mt7902_status_t mt7902_wfdma_disable(struct mt7902_dev *dev, bool reset, uint32_t max_polls);
mt7902_status_t mt7902_wfdma_enable(struct mt7902_dev *dev);
mt7902_status_t mt7902_ring_program(struct mt7902_dev *dev, struct mt7902_ring *ring,
                                    uint32_t reg_base, uint32_t hw_idx, uint32_t ndesc,
                                    struct mt76_desc *desc, uint64_t desc_dma, bool is_rx);
mt7902_status_t mt7902_ring_enqueue(struct mt7902_dev *dev, struct mt7902_ring *ring,
                                    uint32_t buf0_dma, uint16_t len0,
                                    uint32_t buf1_dma, uint16_t len1,
                                    bool kick_hw);
uint32_t        mt7902_ring_reap(struct mt7902_ring *ring, uint32_t budget);
mt7902_status_t mt7902_rx_fill(struct mt7902_dev *dev, struct mt7902_ring *ring,
                               uint32_t buf_dma, uint16_t buf_len);

/* Firmware parsers (Connac2 ROM patch + RAM image) */
mt7902_status_t mt7902_parse_rom_patch(const uint8_t *buf, size_t len, struct mt7902_patch_parsed *out);
mt7902_status_t mt7902_parse_ram_fw(const uint8_t *buf, size_t len, struct mt7902_fw_parsed *out);

/* MCU command & FWDL scatter framing */
size_t          mt7902_mcu_build_txd(struct mt7902_dev *dev, uint8_t *dst, size_t dst_cap,
                                     uint8_t cid, const void *payload, size_t payload_len,
                                     bool is_fwdl);
mt7902_status_t mt7902_fwdl_enqueue_region(struct mt7902_dev *dev, uint32_t target_addr,
                                           uint32_t region_len, uint32_t dl_mode,
                                           uint32_t dma_scratch_base, uint32_t *chunks_sent);

/* Connac2 MCU firmware download (openwrt/mt76 mt76_connac2_load_patch / load_ram) */
void            mt7902_attach_mcu_bufs(struct mt7902_dev *dev,
                                       uint8_t *tx_buf, uint32_t tx_dma, uint32_t tx_cap,
                                       uint8_t *rx_buf, uint32_t rx_dma, uint32_t rx_len);
mt7902_status_t mt7902_mcu_send(struct mt7902_dev *dev, uint8_t cid,
                                const void *payload, size_t payload_len, bool wait_resp);
mt7902_status_t mt7902_download_firmware(struct mt7902_dev *dev,
                                         const uint8_t *patch_buf, size_t patch_len,
                                         const uint8_t *fw_buf, size_t fw_len);

/* Firmware discovery (never redistributes blobs; caller supplies a directory) */
bool            mt7902_usb_bt_match(uint16_t vendor_id, uint16_t product_id);
mt7902_status_t mt7902_parse_bt_fw(const uint8_t *buf, size_t len);
mt7902_status_t mt7902_fw_search_paths(const char *filename, char *out, size_t out_sz);
mt7902_status_t mt7902_load_firmware_dir(const char *dir, struct mt7902_fw_bundle *out);
void            mt7902_free_firmware(struct mt7902_fw_bundle *fw);

/* Probe without firmware, then full bring-up & teardown */
mt7902_status_t mt7902_hw_probe(struct mt7902_dev *dev);
mt7902_status_t mt7902_hw_init(struct mt7902_dev *dev,
                               const uint8_t *patch_buf, size_t patch_len,
                               const uint8_t *fw_buf, size_t fw_len,
                               uint32_t fwdl_scratch_dma);
void            mt7902_hw_deinit(struct mt7902_dev *dev);

#ifdef __cplusplus
}
#endif

#endif /* PD_MT7902_HW_H */
