/* SPDX-License-Identifier: BSD-3-Clause-Clear */
/*
 * Portable MediaTek MT7902 Hardware Core Implementation.
 * Register map, L1 remap, WFDMA0 layout, and Connac2 firmware/MCU formats
 * follow upstream openwrt/mt76 (commit ddead0a725dee429bfd4a07be0402c880325ae27).
 */

#include "mt7902_hw.h"
#include <string.h>

static uint32_t read_be32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) |
           ((uint32_t)p[2] << 8)  | (uint32_t)p[3];
}

static uint32_t read_le32(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) |
           ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

static uint32_t read_be32_u32(uint32_t v) {
    const uint8_t *p = (const uint8_t *)&v;
    return read_be32(p);
}

static uint32_t read_le32_u32(uint32_t v) {
    const uint8_t *p = (const uint8_t *)&v;
    return read_le32(p);
}

bool mt7902_pci_match(uint16_t vendor_id, uint16_t device_id) {
    return vendor_id == PCI_VENDOR_ID_MEDIATEK && device_id == PCI_DEVICE_ID_MT7902;
}

bool mt7902_is_acer_a315_24p(uint16_t subvendor_id, uint16_t subdevice_id) {
    return subvendor_id == PCI_SUBVENDOR_ID_AZUREWAVE &&
           subdevice_id == PCI_SUBDEVICE_ID_ACER_A315_24P;
}

/* Fixed BAR0 remap table from openwrt/mt76 mt7921/pci.c:__mt7921_reg_addr() */
struct mt7902_reg_map {
    uint32_t phys;
    uint32_t maps;
    uint32_t size;
};

static const struct mt7902_reg_map k_fixed_map[] = {
    { 0x820d0000U, 0x30000U, 0x10000U }, /* WF_LMAC_TOP (WF_WTBLON) */
    { 0x820ed000U, 0x24800U, 0x00800U }, /* WF_LMAC_TOP BN0 (WF_MIB) */
    { 0x820e4000U, 0x21000U, 0x00400U }, /* WF_LMAC_TOP BN0 (WF_TMAC) */
    { 0x820e7000U, 0x21e00U, 0x00200U }, /* WF_LMAC_TOP BN0 (WF_DMA) */
    { 0x820eb000U, 0x24200U, 0x00400U }, /* WF_LMAC_TOP BN0 (WF_LPON) */
    { 0x820e2000U, 0x20800U, 0x00400U }, /* WF_LMAC_TOP BN0 (WF_AGG) */
    { 0x820e3000U, 0x20c00U, 0x00400U }, /* WF_LMAC_TOP BN0 (WF_ARB) */
    { 0x820e5000U, 0x21400U, 0x00800U }, /* WF_LMAC_TOP BN0 (WF_RMAC) */
    { 0x00400000U, 0x80000U, 0x10000U }, /* WF_MCU_SYSRAM */
    { 0x00410000U, 0x90000U, 0x10000U }, /* WF_MCU_SYSRAM (configure register) */
    { 0x40000000U, 0x70000U, 0x10000U }, /* WF_UMAC_SYSRAM */
    { 0x54000000U, 0x02000U, 0x01000U }, /* WFDMA PCIE0 MCU DMA0 */
    { 0x55000000U, 0x03000U, 0x01000U }, /* WFDMA PCIE0 MCU DMA1 */
    { 0x58000000U, 0x06000U, 0x01000U }, /* WFDMA PCIE1 MCU DMA0 (MEM_DMA) */
    { 0x59000000U, 0x07000U, 0x01000U }, /* WFDMA PCIE1 MCU DMA1 */
    { 0x7c000000U, 0xf0000U, 0x10000U }, /* CONN_INFRA */
    { 0x7c020000U, 0xd0000U, 0x10000U }, /* CONN_INFRA, WFDMA */
    { 0x7c060000U, 0xe0000U, 0x10000U }, /* CONN_INFRA, conn_host_csr_top */
    { 0x80020000U, 0xb0000U, 0x10000U }, /* WF_TOP_MISC_OFF */
    { 0x81020000U, 0xc0000U, 0x10000U }, /* WF_TOP_MISC_ON */
    { 0x820c0000U, 0x08000U, 0x04000U }, /* WF_UMAC_TOP (PLE) */
    { 0x820c8000U, 0x0c000U, 0x02000U }, /* WF_UMAC_TOP (PSE) */
    { 0x820cc000U, 0x0e000U, 0x01000U }, /* WF_UMAC_TOP (PP) */
    { 0x820cd000U, 0x0f000U, 0x01000U }, /* WF_MDP_TOP */
    { 0x74030000U, 0x10000U, 0x10000U }, /* PCIE_MAC_IREG */
    { 0x820ce000U, 0x21c00U, 0x00200U }, /* WF_LMAC_TOP (WF_SEC) */
    { 0x820cf000U, 0x22000U, 0x01000U }, /* WF_LMAC_TOP (WF_PF) */
    { 0x820e0000U, 0x20000U, 0x00400U }, /* WF_LMAC_TOP BN0 (WF_CFG) */
    { 0x820e1000U, 0x20400U, 0x00200U }, /* WF_LMAC_TOP BN0 (WF_TRB) */
    { 0x820e9000U, 0x23400U, 0x00200U }, /* WF_LMAC_TOP BN0 (WF_WTBLOFF) */
    { 0x820ea000U, 0x24000U, 0x00200U }, /* WF_LMAC_TOP BN0 (WF_ETBF) */
    { 0x820ec000U, 0x24600U, 0x00200U }, /* WF_LMAC_TOP BN0 (WF_INT) */
    { 0x820f0000U, 0xa0000U, 0x00400U }, /* WF_LMAC_TOP BN1 (WF_CFG) */
    { 0x820f1000U, 0xa0600U, 0x00200U }, /* WF_LMAC_TOP BN1 (WF_TRB) */
    { 0x820f2000U, 0xa0800U, 0x00400U }, /* WF_LMAC_TOP BN1 (WF_AGG) */
    { 0x820f3000U, 0xa0c00U, 0x00400U }, /* WF_LMAC_TOP BN1 (WF_ARB) */
    { 0x820f4000U, 0xa1000U, 0x00400U }, /* WF_LMAC_TOP BN1 (WF_TMAC) */
    { 0x820f5000U, 0xa1400U, 0x00800U }, /* WF_LMAC_TOP BN1 (WF_RMAC) */
    { 0x820f7000U, 0xa1e00U, 0x00200U }, /* WF_LMAC_TOP BN1 (WF_DMA) */
    { 0x820f9000U, 0xa3400U, 0x00200U }, /* WF_LMAC_TOP BN1 (WF_WTBLOFF) */
    { 0x820fa000U, 0xa4000U, 0x00200U }, /* WF_LMAC_TOP BN1 (WF_ETBF) */
    { 0x820fb000U, 0xa4200U, 0x00400U }, /* WF_LMAC_TOP BN1 (WF_LPON) */
    { 0x820fc000U, 0xa4600U, 0x00200U }, /* WF_LMAC_TOP BN1 (WF_INT) */
    { 0x820fd000U, 0xa4800U, 0x00800U }, /* WF_LMAC_TOP BN1 (WF_MIB) */
};

mt7902_status_t mt7902_reg_translate(struct mt7902_dev *dev, uint32_t addr, uint32_t *bar_ofs) {
    if (!dev || !bar_ofs)
        return MT7902_ERR_INVAL;

    if (addr < 0x100000U) {
        *bar_ofs = addr;
        return MT7902_OK;
    }

    for (size_t i = 0; i < sizeof(k_fixed_map) / sizeof(k_fixed_map[0]); i++) {
        if (addr >= k_fixed_map[i].phys) {
            uint32_t ofs = addr - k_fixed_map[i].phys;
            if (ofs < k_fixed_map[i].size) {
                *bar_ofs = k_fixed_map[i].maps + ofs;
                return MT7902_OK;
            }
        }
    }

    /* L1 dynamic remap window (mt7921/pci.c lines 155-158) */
    if ((addr >= 0x18000000U && addr < 0x18c00000U) ||
        (addr >= 0x70000000U && addr < 0x78000000U) ||
        (addr >= 0x7c000000U && addr < 0x7c400000U)) {
        uint32_t base = (addr & MT_HIF_REMAP_L1_BASE) >> 16;
        uint32_t offset = addr & MT_HIF_REMAP_L1_OFFSET;
        if (!dev->l1_base_valid || dev->l1_base_cached != base) {
            uint32_t cur = dev->bus.rr(dev->bus_ctx, MT_HIF_REMAP_L1);
            cur = (cur & ~MT_HIF_REMAP_L1_MASK) | (base & MT_HIF_REMAP_L1_MASK);
            dev->bus.wr(dev->bus_ctx, MT_HIF_REMAP_L1, cur);
            /* Read-back flush to ensure PCIe posted write completes */
            (void)dev->bus.rr(dev->bus_ctx, MT_HIF_REMAP_L1);
            dev->l1_base_cached = base;
            dev->l1_base_valid = true;
        }
        *bar_ofs = MT_HIF_REMAP_BASE_L1 + offset;
        return MT7902_OK;
    }

    return MT7902_ERR_UNMAPPED_ADDR;
}

uint32_t mt7902_rr(struct mt7902_dev *dev, uint32_t addr) {
    uint32_t ofs = 0;
    if (mt7902_reg_translate(dev, addr, &ofs) != MT7902_OK)
        return 0xffffffffU;
    return dev->bus.rr(dev->bus_ctx, ofs);
}

void mt7902_wr(struct mt7902_dev *dev, uint32_t addr, uint32_t val) {
    uint32_t ofs = 0;
    if (mt7902_reg_translate(dev, addr, &ofs) != MT7902_OK)
        return;
    dev->bus.wr(dev->bus_ctx, ofs, val);
}

uint32_t mt7902_rmw(struct mt7902_dev *dev, uint32_t addr, uint32_t mask, uint32_t val) {
    uint32_t cur = mt7902_rr(dev, addr);
    uint32_t next = (cur & ~mask) | (val & mask);
    mt7902_wr(dev, addr, next);
    return next;
}

mt7902_status_t mt7902_drv_own(struct mt7902_dev *dev, uint32_t max_polls) {
    if (!dev || max_polls == 0)
        return MT7902_ERR_INVAL;

    mt7902_wr(dev, MT_CONN_ON_LPCTL, PCIE_LPCR_HOST_CLR_OWN);
    for (uint32_t i = 0; i < max_polls; i++) {
        uint32_t v = mt7902_rr(dev, MT_CONN_ON_LPCTL);
        if ((v & PCIE_LPCR_HOST_OWN_SYNC) == 0U) {
            dev->drv_owned = true;
            return MT7902_OK;
        }
        if (dev->bus.udelay)
            dev->bus.udelay(dev->bus_ctx, 100U);
    }
    return MT7902_ERR_TIMEOUT;
}

mt7902_status_t mt7902_fw_own(struct mt7902_dev *dev) {
    if (!dev)
        return MT7902_ERR_INVAL;
    mt7902_wr(dev, MT_CONN_ON_LPCTL, PCIE_LPCR_HOST_SET_OWN);
    dev->drv_owned = false;
    return MT7902_OK;
}

void mt7902_get_dma_layout(uint32_t chip_id, struct mt7902_dma_layout *out) {
    if (!out)
        return;
    out->band0_txq = MT7902_TXQ_BAND0;
    out->fwdl_txq = MT7902_TXQ_FWDL;
    if (chip_id == MT_CHIP_ID_MT7902) {
        /* Exact MT7902 layout from openwrt/mt76 mt7921/pci.c lines 206-215 */
        out->mcu_wm_txq = MT7902_TXQ_MCU_WM;
        out->mcu_rx_ring_size = MT7902_RX_MCU_RING_SIZE;
        out->has_mcu_wa = false;
    } else {
        /* Generic MT7921/MT7922 fallback */
        out->mcu_wm_txq = 17U;
        out->mcu_rx_ring_size = 8U;
        out->has_mcu_wa = true;
    }
}

mt7902_status_t mt7902_wfdma_disable(struct mt7902_dev *dev, bool reset, uint32_t max_polls) {
    if (!dev || max_polls == 0)
        return MT7902_ERR_INVAL;

    uint32_t clr = MT_WFDMA0_GLO_CFG_TX_DMA_EN |
                   MT_WFDMA0_GLO_CFG_RX_DMA_EN |
                   MT_WFDMA0_GLO_CFG_CSR_DISP_BASE_PTR_CHAIN_EN |
                   MT_WFDMA0_GLO_CFG_OMIT_TX_INFO |
                   MT_WFDMA0_GLO_CFG_OMIT_RX_INFO |
                   MT_WFDMA0_GLO_CFG_OMIT_RX_INFO_PFET2;
    mt7902_rmw(dev, MT_WFDMA0_GLO_CFG, clr, 0U);

    uint32_t busy_mask = MT_WFDMA0_GLO_CFG_TX_DMA_BUSY | MT_WFDMA0_GLO_CFG_RX_DMA_BUSY;
    bool idle = false;
    for (uint32_t i = 0; i < max_polls; i++) {
        if ((mt7902_rr(dev, MT_WFDMA0_GLO_CFG) & busy_mask) == 0U) {
            idle = true;
            break;
        }
        if (dev->bus.udelay)
            dev->bus.udelay(dev->bus_ctx, 50U);
    }
    if (!idle)
        return MT7902_ERR_TIMEOUT;

    if (reset) {
        mt7902_rmw(dev, MT_WFDMA0_RST,
                   MT_WFDMA0_RST_DMASHDL_ALL_RST | MT_WFDMA0_RST_LOGIC_RST,
                   0U);
        mt7902_rmw(dev, MT_WFDMA0_RST,
                   MT_WFDMA0_RST_DMASHDL_ALL_RST | MT_WFDMA0_RST_LOGIC_RST,
                   MT_WFDMA0_RST_DMASHDL_ALL_RST | MT_WFDMA0_RST_LOGIC_RST);
        mt7902_wr(dev, MT_WFDMA0_RST_DTX_PTR, ~0U);
        mt7902_wr(dev, MT_WFDMA0_RST_DRX_PTR, ~0U);
    }

    dev->dma_enabled = false;
    return MT7902_OK;
}

mt7902_status_t mt7902_wfdma_enable(struct mt7902_dev *dev) {
    if (!dev)
        return MT7902_ERR_INVAL;

    uint32_t set = MT_WFDMA0_GLO_CFG_TX_DMA_EN |
                   MT_WFDMA0_GLO_CFG_RX_DMA_EN |
                   MT_WFDMA0_GLO_CFG_TX_WB_DDONE |
                   MT_WFDMA0_GLO_CFG_RX_WB_DDONE |
                   MT_WFDMA0_GLO_CFG_FIFO_LITTLE_ENDIAN |
                   MT_WFDMA0_GLO_CFG_OMIT_TX_INFO |
                   MT_WFDMA0_GLO_CFG_OMIT_RX_INFO_PFET2 |
                   MT_WFDMA0_GLO_CFG_FW_DWLD_BYPASS_DMASHDL |
                   MT_WFDMA0_GLO_CFG_CSR_DISP_BASE_PTR_CHAIN_EN;
    mt7902_rmw(dev, MT_WFDMA0_GLO_CFG, set, set);
    dev->dma_enabled = true;
    return MT7902_OK;
}

mt7902_status_t mt7902_ring_program(struct mt7902_dev *dev, struct mt7902_ring *ring,
                                    uint32_t reg_base, uint32_t hw_idx, uint32_t ndesc,
                                    struct mt76_desc *desc, uint64_t desc_dma, bool is_rx) {
    if (!dev || !ring || !desc || ndesc == 0)
        return MT7902_ERR_INVAL;

    memset(ring, 0, sizeof(*ring));
    memset(desc, 0, ndesc * sizeof(struct mt76_desc));

    ring->reg_base = reg_base + hw_idx * MT_RING_SIZE_STRIDE;
    ring->hw_idx = hw_idx;
    ring->ndesc = ndesc;
    ring->desc = desc;
    ring->desc_dma = desc_dma;

    if (!is_rx) {
        /* TX descriptors start with DMA_DONE set (owned by host) */
        for (uint32_t i = 0; i < ndesc; i++)
            desc[i].ctrl = MT_DMA_CTL_DMA_DONE;
    }

    mt7902_wr(dev, ring->reg_base + offsetof(struct mt76_queue_regs, desc_base),
              (uint32_t)(desc_dma & 0xffffffffULL));
    mt7902_wr(dev, ring->reg_base + offsetof(struct mt76_queue_regs, ring_size), ndesc);
    mt7902_wr(dev, ring->reg_base + offsetof(struct mt76_queue_regs, cpu_idx), 0U);
    return MT7902_OK;
}

mt7902_status_t mt7902_ring_enqueue(struct mt7902_dev *dev, struct mt7902_ring *ring,
                                    uint32_t buf0_dma, uint16_t len0,
                                    uint32_t buf1_dma, uint16_t len1,
                                    bool kick_hw) {
    if (!dev || !ring || !ring->desc || ring->ndesc == 0)
        return MT7902_ERR_INVAL;
    if (ring->queued >= ring->ndesc - 1U)
        return MT7902_ERR_RING_FULL;

    uint32_t idx = ring->head;
    uint32_t ctrl = (((uint32_t)len0 << MT_DMA_CTL_SD_LEN0_SHIFT) & MT_DMA_CTL_SD_LEN0);
    if (len1 > 0U) {
        ctrl |= ((uint32_t)len1 & MT_DMA_CTL_SD_LEN1) | MT_DMA_CTL_LAST_SEC1;
    } else {
        ctrl |= MT_DMA_CTL_LAST_SEC0;
    }

    ring->desc[idx].buf0 = buf0_dma;
    ring->desc[idx].buf1 = buf1_dma;
    ring->desc[idx].info = 0U;
    ring->desc[idx].ctrl = ctrl; /* DMA_DONE cleared -> handed to hardware */

    ring->head = (idx + 1U) % ring->ndesc;
    ring->queued++;

    if (kick_hw) {
        mt7902_wr(dev, ring->reg_base + offsetof(struct mt76_queue_regs, cpu_idx), ring->head);
    }
    return MT7902_OK;
}

uint32_t mt7902_ring_reap(struct mt7902_ring *ring, uint32_t budget) {
    if (!ring || !ring->desc || ring->ndesc == 0)
        return 0U;

    uint32_t reaped = 0U;
    while (ring->queued > 0U && reaped < budget) {
        if ((ring->desc[ring->tail].ctrl & MT_DMA_CTL_DMA_DONE) == 0U)
            break;
        ring->tail = (ring->tail + 1U) % ring->ndesc;
        ring->queued--;
        reaped++;
    }
    return reaped;
}

mt7902_status_t mt7902_parse_rom_patch(const uint8_t *buf, size_t len, struct mt7902_patch_parsed *out) {
    if (!buf || !out || len < sizeof(struct mt76_connac2_patch_hdr))
        return MT7902_ERR_FW_FORMAT;

    memset(out, 0, sizeof(*out));
    const struct mt76_connac2_patch_hdr *hdr = (const struct mt76_connac2_patch_hdr *)buf;

    memcpy(out->build_date, hdr->build_date, sizeof(hdr->build_date));
    out->build_date[16] = 0;
    memcpy(out->platform, hdr->platform, sizeof(hdr->platform));
    out->platform[4] = 0;
    out->hw_sw_ver = read_be32_u32(hdr->hw_sw_ver);
    out->patch_ver = read_be32_u32(hdr->patch_ver);

    uint32_t n_region = read_be32_u32(hdr->desc.n_region);
    if (n_region == 0U || n_region > MT7902_MAX_FW_REGIONS)
        return MT7902_ERR_FW_FORMAT;

    size_t sec_table_end = sizeof(struct mt76_connac2_patch_hdr) +
                           (size_t)n_region * sizeof(struct mt76_connac2_patch_sec);
    if (sec_table_end > len)
        return MT7902_ERR_FW_BOUNDS;

    const struct mt76_connac2_patch_sec *secs =
        (const struct mt76_connac2_patch_sec *)(buf + sizeof(struct mt76_connac2_patch_hdr));

    uint32_t out_idx = 0U;
    for (uint32_t i = 0; i < n_region; i++) {
        uint32_t type = read_be32_u32(secs[i].type);
        if ((type & PATCH_SEC_TYPE_MASK) != PATCH_SEC_TYPE_INFO)
            continue;

        uint32_t file_offs = read_be32_u32(secs[i].offs);
        uint32_t sec_size  = read_be32_u32(secs[i].size);
        uint32_t addr      = read_be32_u32(secs[i].info.addr);
        uint32_t sec_len   = read_be32_u32(secs[i].info.len);
        uint32_t sec_info  = read_be32_u32(secs[i].info.sec_key_idx);

        if (sec_len == 0U || sec_len > sec_size || (size_t)file_offs + (size_t)sec_len > len)
            return MT7902_ERR_FW_BOUNDS;

        uint32_t enc_type = (sec_info & PATCH_SEC_ENC_TYPE_MASK) >> PATCH_SEC_ENC_TYPE_SHIFT;
        uint32_t dl_mode = DL_MODE_NEED_RSP;
        if (enc_type == PATCH_SEC_ENC_TYPE_AES) {
            uint32_t key_idx = sec_info & 0x3U;
            dl_mode |= DL_MODE_ENCRYPT | DL_MODE_RESET_SEC_IV |
                       ((key_idx << DL_MODE_KEY_IDX_SHIFT) & DL_MODE_KEY_IDX_MASK);
        }

        out->regions[out_idx].file_offset = file_offs;
        out->regions[out_idx].target_addr = addr;
        out->regions[out_idx].len = sec_len;
        out->regions[out_idx].dl_mode = dl_mode;
        out_idx++;
    }

    if (out_idx == 0U)
        return MT7902_ERR_FW_FORMAT;

    out->n_regions = out_idx;
    return MT7902_OK;
}

mt7902_status_t mt7902_parse_ram_fw(const uint8_t *buf, size_t len, struct mt7902_fw_parsed *out) {
    if (!buf || !out || len < sizeof(struct mt76_connac2_fw_trailer))
        return MT7902_ERR_FW_FORMAT;

    memset(out, 0, sizeof(*out));
    const struct mt76_connac2_fw_trailer *hdr =
        (const struct mt76_connac2_fw_trailer *)(buf + len - sizeof(struct mt76_connac2_fw_trailer));

    if (hdr->n_region == 0U || hdr->n_region > MT7902_MAX_FW_REGIONS)
        return MT7902_ERR_FW_FORMAT;

    size_t meta_size = sizeof(struct mt76_connac2_fw_trailer) +
                       (size_t)hdr->n_region * sizeof(struct mt76_connac2_fw_region);
    if (meta_size > len)
        return MT7902_ERR_FW_BOUNDS;

    out->chip_id = hdr->chip_id;
    out->eco_code = hdr->eco_code;
    out->format_ver = hdr->format_ver;
    memcpy(out->fw_ver, hdr->fw_ver, sizeof(hdr->fw_ver));
    out->fw_ver[10] = 0;
    memcpy(out->build_date, hdr->build_date, sizeof(hdr->build_date));
    out->build_date[15] = 0;

    const struct mt76_connac2_fw_region *regions =
        (const struct mt76_connac2_fw_region *)(buf + len - meta_size);

    size_t data_limit = len - meta_size;
    size_t cur_offset = 0U;

    for (uint32_t i = 0; i < hdr->n_region; i++) {
        uint32_t r_addr = read_le32_u32(regions[i].addr);
        uint32_t r_len  = read_le32_u32(regions[i].len);

        if (r_len == 0U || cur_offset + (size_t)r_len > data_limit)
            return MT7902_ERR_FW_BOUNDS;

        uint32_t dl_mode = DL_MODE_NEED_RSP;
        if (regions[i].feature_set & FW_FEATURE_SET_ENCRYPT) {
            uint32_t key_idx = (regions[i].feature_set & FW_FEATURE_SET_KEY_IDX_MASK) >> 1;
            dl_mode |= DL_MODE_ENCRYPT | DL_MODE_RESET_SEC_IV |
                       ((key_idx << DL_MODE_KEY_IDX_SHIFT) & DL_MODE_KEY_IDX_MASK);
        }

        out->regions[i].file_offset = (uint32_t)cur_offset;
        out->regions[i].target_addr = r_addr;
        out->regions[i].len = r_len;
        out->regions[i].dl_mode = dl_mode;
        out->regions[i].type = regions[i].type;
        out->regions[i].feature_set = regions[i].feature_set;
        out->regions[i].override_addr = (regions[i].feature_set & FW_FEATURE_OVERRIDE_ADDR) != 0U;

        if (out->regions[i].override_addr && !out->has_override_addr) {
            out->override_addr = r_addr;
            out->has_override_addr = true;
        }

        cur_offset += r_len;
    }

    out->n_regions = hdr->n_region;
    return MT7902_OK;
}

size_t mt7902_mcu_build_txd(struct mt7902_dev *dev, uint8_t *dst, size_t dst_cap,
                            uint8_t cid, const void *payload, size_t payload_len,
                            bool is_fwdl) {
    if (!dev || !dst)
        return 0U;

    size_t total = sizeof(struct mt76_connac2_mcu_txd) + payload_len;
    if (total > dst_cap)
        return 0U;

    memset(dst, 0, sizeof(struct mt76_connac2_mcu_txd));
    struct mt76_connac2_mcu_txd *txd = (struct mt76_connac2_mcu_txd *)dst;

    /* TXD0: byte count in low 16 bits, packet format = MCU (2 << 23) */
    txd->txd[0] = ((uint32_t)total & 0xffffU) | (2U << 23);
    /* TXD1: long format */
    txd->txd[1] = (1U << 15);

    txd->len = (uint16_t)(total - sizeof(txd->txd));
    txd->pq_id = is_fwdl ? MCU_PQ_ID(0U, 0U) : MT_TX_MCU_PORT_RX_Q0;
    txd->cid = cid;
    txd->pkt_type = MCU_PKT_ID;
    txd->seq = (++dev->mcu_seq) & 0x0fU;
    if (txd->seq == 0U)
        txd->seq = ++dev->mcu_seq;
    txd->s2d_index = 0x00U; /* H2N: Host to WM */

    if (payload && payload_len > 0U)
        memcpy(dst + sizeof(struct mt76_connac2_mcu_txd), payload, payload_len);

    return total;
}

mt7902_status_t mt7902_fwdl_enqueue_region(struct mt7902_dev *dev, uint32_t target_addr,
                                           uint32_t region_len, uint32_t dl_mode,
                                           uint32_t dma_scratch_base, uint32_t *chunks_sent) {
    if (!dev || region_len == 0U)
        return MT7902_ERR_INVAL;

    (void)target_addr;
    (void)dl_mode;

    uint32_t remaining = region_len;
    uint32_t sent = 0U;
    uint32_t dma_ofs = 0U;

    while (remaining > 0U) {
        uint16_t chunk = (remaining > MT_MCU_FWDL_CHUNK_SIZE)
                             ? (uint16_t)MT_MCU_FWDL_CHUNK_SIZE
                             : (uint16_t)remaining;
        mt7902_status_t st = mt7902_ring_enqueue(dev, &dev->tx_fwdl,
                                                 dma_scratch_base + dma_ofs, chunk,
                                                 0U, 0U, true);
        if (st != MT7902_OK)
            return st;
        /* Reap completed descriptors if hardware/sim marked them done */
        (void)mt7902_ring_reap(&dev->tx_fwdl, 8U);
        remaining -= chunk;
        dma_ofs += chunk;
        sent++;
    }

    if (chunks_sent)
        *chunks_sent = sent;
    return MT7902_OK;
}

mt7902_status_t mt7902_hw_init(struct mt7902_dev *dev,
                               const uint8_t *patch_buf, size_t patch_len,
                               const uint8_t *fw_buf, size_t fw_len,
                               uint32_t fwdl_scratch_dma) {
    if (!dev || !dev->bus.rr || !dev->bus.wr)
        return MT7902_ERR_INVAL;

    /* 1. Take driver ownership of Connac2 subsystem */
    mt7902_status_t st = mt7902_drv_own(dev, 100U);
    if (st != MT7902_OK)
        return st;

    /* 2. Read Chip ID & Hardware Revision via L1 remap */
    dev->chip_id = mt7902_rr(dev, MT_HW_CHIPID) & 0xffffU;
    dev->hw_rev  = mt7902_rr(dev, MT_HW_REV);
    if (dev->chip_id != MT_CHIP_ID_MT7902)
        return MT7902_ERR_CHIP_ID;

    mt7902_get_dma_layout(dev->chip_id, &dev->layout);

    /* 3. Disable & reset WFDMA0, then enable */
    st = mt7902_wfdma_disable(dev, true, 100U);
    if (st != MT7902_OK)
        return st;

    /* Program TX Ring 0 ext ctrl per mt7921/pci.c line 229 */
    mt7902_wr(dev, MT_WFDMA0_TX_RING0_EXT_CTRL, 0x4U);

    st = mt7902_wfdma_enable(dev);
    if (st != MT7902_OK)
        return st;

    /* 4. Parse & stream ROM patch over FWDL ring if provided */
    if (patch_buf && patch_len > 0U) {
        struct mt7902_patch_parsed patch;
        st = mt7902_parse_rom_patch(patch_buf, patch_len, &patch);
        if (st != MT7902_OK)
            return st;

        for (uint32_t i = 0; i < patch.n_regions; i++) {
            uint32_t chunks = 0U;
            st = mt7902_fwdl_enqueue_region(dev,
                                            patch.regions[i].target_addr,
                                            patch.regions[i].len,
                                            patch.regions[i].dl_mode,
                                            fwdl_scratch_dma + patch.regions[i].file_offset,
                                            &chunks);
            if (st != MT7902_OK)
                return st;
        }
    }

    /* 5. Parse & stream RAM firmware over FWDL ring if provided */
    if (fw_buf && fw_len > 0U) {
        struct mt7902_fw_parsed fw;
        st = mt7902_parse_ram_fw(fw_buf, fw_len, &fw);
        if (st != MT7902_OK)
            return st;

        for (uint32_t i = 0; i < fw.n_regions; i++) {
            uint32_t chunks = 0U;
            st = mt7902_fwdl_enqueue_region(dev,
                                            fw.regions[i].target_addr,
                                            fw.regions[i].len,
                                            fw.regions[i].dl_mode,
                                            fwdl_scratch_dma + fw.regions[i].file_offset,
                                            &chunks);
            if (st != MT7902_OK)
                return st;
        }
    }

    /* 6. Poll MT_CONN_ON_MISC for N9 WM firmware ready */
    bool ready = false;
    for (uint32_t i = 0; i < 100U; i++) {
        uint32_t misc = mt7902_rr(dev, MT_CONN_ON_MISC);
        if ((misc & MT_TOP_MISC2_FW_N9_RDY) == MT_TOP_MISC2_FW_N9_RDY) {
            ready = true;
            break;
        }
        if (dev->bus.udelay)
            dev->bus.udelay(dev->bus_ctx, 100U);
    }
    if (!ready)
        return MT7902_ERR_TIMEOUT;

    dev->fw_ready = true;

    /* 7. Enable MT7902 host WFDMA0 & PCIe MAC interrupts */
    uint32_t irq_mask = MT_INT_RX_DONE_MT7902 | MT_INT_TX_DONE_BAND0 |
                        MT_INT_TX_DONE_FWDL | MT_INT_MCU_CMD;
    mt7902_wr(dev, MT_WFDMA0_HOST_INT_ENA, irq_mask);
    mt7902_wr(dev, MT_PCIE_MAC_INT_ENABLE, 0xffU);
    return MT7902_OK;
}

void mt7902_hw_deinit(struct mt7902_dev *dev) {
    if (!dev || !dev->bus.wr)
        return;
    mt7902_wr(dev, MT_PCIE_MAC_INT_ENABLE, 0U);
    mt7902_wr(dev, MT_WFDMA0_HOST_INT_ENA, 0U);
    (void)mt7902_wfdma_disable(dev, true, 50U);
    (void)mt7902_fw_own(dev);
    dev->fw_ready = false;
}
