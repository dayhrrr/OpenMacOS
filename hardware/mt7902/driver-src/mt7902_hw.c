/* SPDX-License-Identifier: BSD-3-Clause-Clear */
/*
 * Portable MediaTek MT7902 Hardware Core Implementation.
 * Register map, L1 remap, WFDMA0 layout, and Connac2 firmware/MCU formats
 * follow upstream openwrt/mt76 (commit ddead0a725dee429bfd4a07be0402c880325ae27).
 */

#include "mt7902_hw.h"
#include <stdio.h>
#include <stdlib.h>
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
    } else {
        /* RX descriptors start owned by hardware until buffers are posted. */
        for (uint32_t i = 0; i < ndesc; i++)
            desc[i].ctrl = 0U;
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

mt7902_status_t mt7902_rx_fill(struct mt7902_dev *dev, struct mt7902_ring *ring,
                               uint32_t buf_dma, uint16_t buf_len) {
    if (!dev || !ring || !ring->desc || ring->ndesc == 0 || buf_len == 0)
        return MT7902_ERR_INVAL;
    if (ring->queued >= ring->ndesc - 1U)
        return MT7902_ERR_RING_FULL;

    uint32_t idx = ring->head;
    ring->desc[idx].buf0 = buf_dma;
    ring->desc[idx].buf1 = 0U;
    ring->desc[idx].info = 0U;
    ring->desc[idx].ctrl = (((uint32_t)buf_len << MT_DMA_CTL_SD_LEN0_SHIFT) & MT_DMA_CTL_SD_LEN0) |
                           MT_DMA_CTL_LAST_SEC0;
    ring->head = (idx + 1U) % ring->ndesc;
    ring->queued++;
    mt7902_wr(dev, ring->reg_base + offsetof(struct mt76_queue_regs, cpu_idx), ring->head);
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
        out->regions[i].non_dl = (regions[i].feature_set & FW_FEATURE_NON_DL) != 0U;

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

static void put_le32_buf(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v);
    p[1] = (uint8_t)(v >> 8);
    p[2] = (uint8_t)(v >> 16);
    p[3] = (uint8_t)(v >> 24);
}

static uint32_t le32_from_buf(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) |
           ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

void mt7902_attach_mcu_bufs(struct mt7902_dev *dev,
                            uint8_t *tx_buf, uint32_t tx_dma, uint32_t tx_cap,
                            uint8_t *rx_buf, uint32_t rx_dma, uint32_t rx_len) {
    if (!dev)
        return;
    dev->mcu_tx_buf = tx_buf;
    dev->mcu_tx_dma = tx_dma;
    dev->mcu_tx_cap = tx_cap;
    dev->rx_mcu_buf = rx_buf;
    dev->rx_mcu_dma = rx_dma;
    dev->rx_mcu_buf_len = rx_len;
}

static mt7902_status_t mt7902_wait_tx_done(struct mt7902_dev *dev, struct mt7902_ring *ring,
                                           uint32_t max_polls) {
    for (uint32_t i = 0; i < max_polls; i++) {
        if (mt7902_ring_reap(ring, ring->ndesc) > 0U || ring->queued == 0U)
            return MT7902_OK;
        if (dev->bus.udelay)
            dev->bus.udelay(dev->bus_ctx, 20U);
    }
    return (ring->queued == 0U) ? MT7902_OK : MT7902_ERR_TIMEOUT;
}

static mt7902_status_t mt7902_mcu_wait_event(struct mt7902_dev *dev, uint8_t seq, uint8_t cid) {
    if (!dev->rx_mcu.desc || !dev->rx_mcu_buf)
        return MT7902_OK; /* Host bring-up without a posted RX ring skips wait. */

    for (uint32_t i = 0; i < 200U; i++) {
        if (dev->rx_mcu.queued > 0U &&
            (dev->rx_mcu.desc[dev->rx_mcu.tail].ctrl & MT_DMA_CTL_DMA_DONE) != 0U) {
            const uint8_t *pkt = dev->rx_mcu_buf;
            if (dev->bus.dma_ptr) {
                void *mapped = dev->bus.dma_ptr(dev->bus_ctx, dev->rx_mcu_dma, dev->rx_mcu_buf_len);
                if (mapped)
                    pkt = (const uint8_t *)mapped;
            }
            const struct mt76_connac2_mcu_rxd *rxd = (const struct mt76_connac2_mcu_rxd *)pkt;
            uint32_t status = 0U;
            if (dev->rx_mcu_buf_len >= sizeof(*rxd) + 4U)
                status = le32_from_buf(pkt + sizeof(*rxd));
            else if (dev->rx_mcu_buf_len > sizeof(*rxd))
                status = pkt[sizeof(*rxd)];
            dev->last_mcu_status = status;
            (void)mt7902_ring_reap(&dev->rx_mcu, 1U);
            /* Recycle the single MCU RX buffer. */
            (void)mt7902_rx_fill(dev, &dev->rx_mcu, dev->rx_mcu_dma, (uint16_t)dev->rx_mcu_buf_len);
            if (rxd->seq == seq && (rxd->eid == cid || cid == MCU_CMD_PATCH_SEM_CONTROL))
                return MT7902_OK;
            return MT7902_OK;
        }
        if (dev->bus.udelay)
            dev->bus.udelay(dev->bus_ctx, 50U);
    }
    return MT7902_ERR_TIMEOUT;
}

mt7902_status_t mt7902_mcu_send(struct mt7902_dev *dev, uint8_t cid,
                                const void *payload, size_t payload_len, bool wait_resp) {
    if (!dev || !dev->mcu_tx_buf || dev->mcu_tx_cap == 0U)
        return MT7902_ERR_INVAL;

    size_t n = mt7902_mcu_build_txd(dev, dev->mcu_tx_buf, dev->mcu_tx_cap,
                                    cid, payload, payload_len, cid == MCU_CMD_FW_SCATTER);
    if (n == 0U)
        return MT7902_ERR_INVAL;

    mt7902_status_t st = mt7902_ring_enqueue(dev, &dev->tx_fwdl, dev->mcu_tx_dma,
                                             (uint16_t)n, 0U, 0U, true);
    if (st != MT7902_OK)
        return st;
    st = mt7902_wait_tx_done(dev, &dev->tx_fwdl, 200U);
    if (st != MT7902_OK)
        return st;
    if (!wait_resp)
        return MT7902_OK;
    uint8_t seq = ((const struct mt76_connac2_mcu_txd *)dev->mcu_tx_buf)->seq;
    return mt7902_mcu_wait_event(dev, seq, cid);
}

static mt7902_status_t mt7902_mcu_init_download(struct mt7902_dev *dev, uint32_t addr,
                                                uint32_t len, uint32_t mode) {
    uint8_t req[12];
    put_le32_buf(req + 0, addr);
    put_le32_buf(req + 4, len);
    put_le32_buf(req + 8, mode);
    uint8_t cmd = (addr == MCU_PATCH_ADDRESS_CONNAC2) ? MCU_CMD_PATCH_START_REQ
                                                      : MCU_CMD_TARGET_ADDRESS_LEN_REQ;
    return mt7902_mcu_send(dev, cmd, req, sizeof(req), true);
}

static mt7902_status_t mt7902_mcu_scatter(struct mt7902_dev *dev, const uint8_t *data,
                                          uint32_t len, uint32_t scratch_dma) {
    uint32_t remaining = len;
    uint32_t ofs = 0U;
    while (remaining > 0U) {
        uint32_t chunk = remaining > MT_MCU_FWDL_CHUNK_SIZE ? MT_MCU_FWDL_CHUNK_SIZE : remaining;
        if (!dev->mcu_tx_buf || chunk + sizeof(struct mt76_connac2_mcu_txd) > dev->mcu_tx_cap)
            return MT7902_ERR_INVAL;
        memcpy(dev->mcu_tx_buf + sizeof(struct mt76_connac2_mcu_txd), data + ofs, chunk);
        mt7902_status_t st = mt7902_mcu_send(dev, MCU_CMD_FW_SCATTER,
                                             dev->mcu_tx_buf + sizeof(struct mt76_connac2_mcu_txd),
                                             chunk, false);
        if (st != MT7902_OK)
            return st;
        remaining -= chunk;
        ofs += chunk;
        (void)scratch_dma;
    }
    return MT7902_OK;
}

mt7902_status_t mt7902_fwdl_enqueue_region(struct mt7902_dev *dev, uint32_t target_addr,
                                           uint32_t region_len, uint32_t dl_mode,
                                           uint32_t dma_scratch_base, uint32_t *chunks_sent) {
    if (!dev || region_len == 0U)
        return MT7902_ERR_INVAL;

    /* Prefer the MCU download protocol when TX/RX MCU buffers are attached. */
    if (dev->mcu_tx_buf && dev->bus.dma_ptr) {
        const uint8_t *src = (const uint8_t *)dev->bus.dma_ptr(dev->bus_ctx, dma_scratch_base, region_len);
        if (!src)
            return MT7902_ERR_INVAL;
        mt7902_status_t st = mt7902_mcu_init_download(dev, target_addr, region_len, dl_mode);
        if (st != MT7902_OK)
            return st;
        st = mt7902_mcu_scatter(dev, src, region_len, dma_scratch_base);
        if (chunks_sent) {
            *chunks_sent = (region_len + MT_MCU_FWDL_CHUNK_SIZE - 1U) / MT_MCU_FWDL_CHUNK_SIZE;
        }
        return st;
    }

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
        (void)mt7902_ring_reap(&dev->tx_fwdl, 8U);
        remaining -= chunk;
        dma_ofs += chunk;
        sent++;
    }

    if (chunks_sent)
        *chunks_sent = sent;
    return MT7902_OK;
}

mt7902_status_t mt7902_download_firmware(struct mt7902_dev *dev,
                                         const uint8_t *patch_buf, size_t patch_len,
                                         const uint8_t *fw_buf, size_t fw_len) {
    if (!dev)
        return MT7902_ERR_INVAL;
    if ((!patch_buf || patch_len == 0U) && (!fw_buf || fw_len == 0U))
        return MT7902_ERR_NO_FW;
    if (!dev->mcu_tx_buf)
        return MT7902_ERR_INVAL;

    mt7902_status_t st;
    if (patch_buf && patch_len > 0U) {
        struct mt7902_patch_parsed patch;
        st = mt7902_parse_rom_patch(patch_buf, patch_len, &patch);
        if (st != MT7902_OK)
            return st;

        uint8_t sem_get[4];
        put_le32_buf(sem_get, PATCH_SEM_GET);
        st = mt7902_mcu_send(dev, MCU_CMD_PATCH_SEM_CONTROL, sem_get, sizeof(sem_get), true);
        if (st != MT7902_OK)
            return st;
        if (dev->last_mcu_status != PATCH_IS_DL) {
            for (uint32_t i = 0; i < patch.n_regions; i++) {
                st = mt7902_mcu_init_download(dev, patch.regions[i].target_addr,
                                              patch.regions[i].len, patch.regions[i].dl_mode);
                if (st != MT7902_OK)
                    return st;
                st = mt7902_mcu_scatter(dev, patch_buf + patch.regions[i].file_offset,
                                        patch.regions[i].len, 0U);
                if (st != MT7902_OK)
                    return st;
            }
            uint8_t finish[4] = { 0, 0, 0, 0 };
            st = mt7902_mcu_send(dev, MCU_CMD_PATCH_FINISH_REQ, finish, sizeof(finish), true);
            if (st != MT7902_OK)
                return st;
        }
        uint8_t sem_rel[4];
        put_le32_buf(sem_rel, PATCH_SEM_RELEASE);
        st = mt7902_mcu_send(dev, MCU_CMD_PATCH_SEM_CONTROL, sem_rel, sizeof(sem_rel), true);
        if (st != MT7902_OK)
            return st;
    }

    if (fw_buf && fw_len > 0U) {
        struct mt7902_fw_parsed fw;
        st = mt7902_parse_ram_fw(fw_buf, fw_len, &fw);
        if (st != MT7902_OK)
            return st;
        for (uint32_t i = 0; i < fw.n_regions; i++) {
            if (fw.regions[i].non_dl)
                continue;
            st = mt7902_mcu_init_download(dev, fw.regions[i].target_addr,
                                          fw.regions[i].len, fw.regions[i].dl_mode);
            if (st != MT7902_OK)
                return st;
            st = mt7902_mcu_scatter(dev, fw_buf + fw.regions[i].file_offset,
                                    fw.regions[i].len, 0U);
            if (st != MT7902_OK)
                return st;
        }
        uint8_t start[8];
        uint32_t option = fw.has_override_addr ? FW_START_OVERRIDE : 0U;
        put_le32_buf(start + 0, option);
        put_le32_buf(start + 4, fw.override_addr);
        st = mt7902_mcu_send(dev, MCU_CMD_FW_START_REQ, start, sizeof(start), true);
        if (st != MT7902_OK)
            return st;
    }
    return MT7902_OK;
}

bool mt7902_usb_bt_match(uint16_t vendor_id, uint16_t product_id) {
    return vendor_id == USB_VENDOR_ID_IMC && product_id == USB_PRODUCT_ID_MT7902_BT;
}

mt7902_status_t mt7902_parse_bt_fw(const uint8_t *buf, size_t len) {
    if (!buf || len < MT7902_BT_FW_MIN_BYTES)
        return MT7902_ERR_FW_FORMAT;
    /* linux-firmware BT_RAM_CODE_MT7902_1_1_hdr.bin starts with a build timestamp then "ALPS". */
    if (memcmp(buf + 16, "ALPS", 4) != 0)
        return MT7902_ERR_FW_FORMAT;
    return MT7902_OK;
}

static bool file_readable(const char *path) {
    FILE *f = fopen(path, "rb");
    if (!f)
        return false;
    fclose(f);
    return true;
}

mt7902_status_t mt7902_fw_search_paths(const char *filename, char *out, size_t out_sz) {
    if (!filename || !out || out_sz < 8U)
        return MT7902_ERR_INVAL;

    const char *env = getenv("MT7902_FW_DIR");
    const char *dirs[6];
    size_t n = 0U;
    if (env && env[0])
        dirs[n++] = env;
    dirs[n++] = PD_MT7902_FW_DIR;
    dirs[n++] = "firmware/mediatek";
    dirs[n++] = "/lib/firmware/mediatek";
    dirs[n++] = "/usr/lib/firmware/mediatek";

    for (size_t i = 0; i < n; i++) {
        int wrote = snprintf(out, out_sz, "%s/%s", dirs[i], filename);
        if (wrote > 0 && (size_t)wrote < out_sz && file_readable(out))
            return MT7902_OK;
    }
    return MT7902_ERR_NO_FW;
}

static uint8_t *slurp_file(const char *path, size_t *out_len) {
    FILE *f = fopen(path, "rb");
    if (!f)
        return NULL;
    if (fseek(f, 0, SEEK_END) != 0) {
        fclose(f);
        return NULL;
    }
    long sz = ftell(f);
    if (sz <= 0) {
        fclose(f);
        return NULL;
    }
    rewind(f);
    uint8_t *buf = (uint8_t *)malloc((size_t)sz);
    if (!buf) {
        fclose(f);
        return NULL;
    }
    size_t n = fread(buf, 1, (size_t)sz, f);
    fclose(f);
    if (n != (size_t)sz) {
        free(buf);
        return NULL;
    }
    *out_len = n;
    return buf;
}

mt7902_status_t mt7902_load_firmware_dir(const char *dir, struct mt7902_fw_bundle *out) {
    if (!out)
        return MT7902_ERR_INVAL;
    memset(out, 0, sizeof(*out));

    char patch_path[4096], wm_path[4096], bt_path[4096];
    if (dir && dir[0]) {
        snprintf(patch_path, sizeof patch_path, "%s/WIFI_MT7902_patch_mcu_1_1_hdr.bin", dir);
        snprintf(wm_path, sizeof wm_path, "%s/WIFI_RAM_CODE_MT7902_1.bin", dir);
        snprintf(bt_path, sizeof bt_path, "%s/BT_RAM_CODE_MT7902_1_1_hdr.bin", dir);
    } else {
        if (mt7902_fw_search_paths("WIFI_MT7902_patch_mcu_1_1_hdr.bin", patch_path, sizeof patch_path) != MT7902_OK)
            return MT7902_ERR_NO_FW;
        if (mt7902_fw_search_paths("WIFI_RAM_CODE_MT7902_1.bin", wm_path, sizeof wm_path) != MT7902_OK)
            return MT7902_ERR_NO_FW;
        (void)mt7902_fw_search_paths("BT_RAM_CODE_MT7902_1_1_hdr.bin", bt_path, sizeof bt_path);
    }

    out->patch = slurp_file(patch_path, &out->patch_len);
    out->wm = slurp_file(wm_path, &out->wm_len);
    if (!out->patch || !out->wm) {
        mt7902_free_firmware(out);
        return MT7902_ERR_NO_FW;
    }
    out->bt = slurp_file(bt_path, &out->bt_len);
    if (out->bt && mt7902_parse_bt_fw(out->bt, out->bt_len) != MT7902_OK) {
        free(out->bt);
        out->bt = NULL;
        out->bt_len = 0U;
    }
    return MT7902_OK;
}

void mt7902_free_firmware(struct mt7902_fw_bundle *fw) {
    if (!fw)
        return;
    free(fw->patch);
    free(fw->wm);
    free(fw->bt);
    memset(fw, 0, sizeof(*fw));
}

mt7902_status_t mt7902_hw_probe(struct mt7902_dev *dev) {
    if (!dev || !dev->bus.rr || !dev->bus.wr)
        return MT7902_ERR_INVAL;

    mt7902_status_t st = mt7902_drv_own(dev, 100U);
    if (st != MT7902_OK)
        return st;

    dev->chip_id = mt7902_rr(dev, MT_HW_CHIPID) & 0xffffU;
    dev->hw_rev  = mt7902_rr(dev, MT_HW_REV);
    if (dev->chip_id != MT_CHIP_ID_MT7902)
        return MT7902_ERR_CHIP_ID;

    mt7902_get_dma_layout(dev->chip_id, &dev->layout);
    return MT7902_OK;
}

mt7902_status_t mt7902_hw_init(struct mt7902_dev *dev,
                               const uint8_t *patch_buf, size_t patch_len,
                               const uint8_t *fw_buf, size_t fw_len,
                               uint32_t fwdl_scratch_dma) {
    if (!dev || !dev->bus.rr || !dev->bus.wr)
        return MT7902_ERR_INVAL;

    mt7902_status_t st = mt7902_hw_probe(dev);
    if (st != MT7902_OK)
        return st;

    st = mt7902_wfdma_disable(dev, true, 100U);
    if (st != MT7902_OK)
        return st;

    mt7902_wr(dev, MT_WFDMA0_TX_RING0_EXT_CTRL, 0x4U);

    st = mt7902_wfdma_enable(dev);
    if (st != MT7902_OK)
        return st;

    if (dev->rx_mcu.desc && dev->rx_mcu_buf && dev->rx_mcu.queued == 0U) {
        st = mt7902_rx_fill(dev, &dev->rx_mcu, dev->rx_mcu_dma, (uint16_t)dev->rx_mcu_buf_len);
        if (st != MT7902_OK)
            return st;
    }

    if ((patch_buf && patch_len > 0U) || (fw_buf && fw_len > 0U)) {
        if (dev->mcu_tx_buf) {
            st = mt7902_download_firmware(dev, patch_buf, patch_len, fw_buf, fw_len);
        } else {
            /* Legacy raw FWDL path used only when MCU bounce buffers are absent. */
            if (patch_buf && patch_len > 0U) {
                struct mt7902_patch_parsed patch;
                st = mt7902_parse_rom_patch(patch_buf, patch_len, &patch);
                if (st != MT7902_OK)
                    return st;
                for (uint32_t i = 0; i < patch.n_regions; i++) {
                    uint32_t chunks = 0U;
                    st = mt7902_fwdl_enqueue_region(dev, patch.regions[i].target_addr,
                                                    patch.regions[i].len, patch.regions[i].dl_mode,
                                                    fwdl_scratch_dma + patch.regions[i].file_offset,
                                                    &chunks);
                    if (st != MT7902_OK)
                        return st;
                }
            } else {
                st = MT7902_OK;
            }
            if (st == MT7902_OK && fw_buf && fw_len > 0U) {
                struct mt7902_fw_parsed fw;
                st = mt7902_parse_ram_fw(fw_buf, fw_len, &fw);
                if (st != MT7902_OK)
                    return st;
                for (uint32_t i = 0; i < fw.n_regions; i++) {
                    if (fw.regions[i].non_dl)
                        continue;
                    uint32_t chunks = 0U;
                    st = mt7902_fwdl_enqueue_region(dev, fw.regions[i].target_addr,
                                                    fw.regions[i].len, fw.regions[i].dl_mode,
                                                    fwdl_scratch_dma + fw.regions[i].file_offset,
                                                    &chunks);
                    if (st != MT7902_OK)
                        return st;
                }
            }
        }
        if (st != MT7902_OK)
            return st;
    }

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
