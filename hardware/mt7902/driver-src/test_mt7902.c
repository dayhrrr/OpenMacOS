/* SPDX-License-Identifier: BSD-3-Clause-Clear */
/*
 * Host Unit Tests + Virtual MT7902 MMIO/WFDMA0 Hardware Simulator
 * Verifies PCI matching, Connac2 fixed-map & L1 remap, LPCTL ownership,
 * MT7902 WFDMA0 ring layout quirks, Connac2 ROM patch + RAM firmware parsers,
 * MCU TXD + FWDL scatter framing, and end-to-end mt7902_hw_init() / deinit().
 */

#define _DEFAULT_SOURCE
#include "mt7902_hw.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* ---- Virtual MT7902 PCIe BAR0 + L1 Remap + WFDMA0 Simulator ---- */
struct sim_dma_slot {
    uint32_t dma;
    uint8_t *ptr;
    uint32_t len;
};

struct sim_mt7902 {
    uint32_t bar0[0x100000U / 4U];
    uint32_t lpctl_polls;
    uint32_t fw_ready_polls;
    uint32_t wfdma_tx_kicks;
    uint32_t l1_writes;
    uint32_t mcu_cmds;
    uint8_t  last_mcu_cid;
    struct mt7902_dev *dev_ref;
    struct sim_dma_slot dma[8];
    uint32_t ndma;
};

static void sim_complete_mcu(struct sim_mt7902 *sim);

static uint32_t sim_rr(void *ctx, uint32_t bar_ofs) {
    struct sim_mt7902 *sim = (struct sim_mt7902 *)ctx;
    assert(bar_ofs < sizeof(sim->bar0) && (bar_ofs & 3U) == 0U);

    /* Simulate L1 remap window at 0x40000..0x4ffff */
    if (bar_ofs >= MT_HIF_REMAP_BASE_L1 && bar_ofs < MT_HIF_REMAP_BASE_L1 + 0x10000U) {
        uint32_t l1_base = (sim->bar0[MT_HIF_REMAP_L1 / 4U] & MT_HIF_REMAP_L1_MASK) << 16;
        uint32_t phys = l1_base | (bar_ofs - MT_HIF_REMAP_BASE_L1);
        if (phys == MT_HW_CHIPID)
            return 0x00007902U;
        if (phys == MT_HW_REV)
            return 0x00008a10U;
        return 0xdeadbeefU;
    }

    /* Fixed-map MT_CONN_ON_LPCTL (0x7c060010 -> BAR0 0xe0010) */
    if (bar_ofs == 0xe0010U) {
        sim->lpctl_polls++;
        if (sim->lpctl_polls >= 2U)
            sim->bar0[bar_ofs / 4U] &= ~PCIE_LPCR_HOST_OWN_SYNC;
    }

    /* Fixed-map MT_CONN_ON_MISC (0x7c0600f0 -> BAR0 0xe00f0) */
    if (bar_ofs == 0xe00f0U) {
        sim->fw_ready_polls++;
        if (sim->fw_ready_polls >= 2U)
            sim->bar0[bar_ofs / 4U] |= MT_TOP_MISC2_FW_N9_RDY;
    }

    return sim->bar0[bar_ofs / 4U];
}

static void sim_wr(void *ctx, uint32_t bar_ofs, uint32_t val) {
    struct sim_mt7902 *sim = (struct sim_mt7902 *)ctx;
    assert(bar_ofs < sizeof(sim->bar0) && (bar_ofs & 3U) == 0U);

    if (bar_ofs == MT_HIF_REMAP_L1)
        sim->l1_writes++;

    /* Track FWDL TX ring cpu_idx kicks and simulate immediate DMA completion */
    uint32_t fwdl_cpu_ofs = MT_TX_RING_BASE + MT7902_TXQ_FWDL * MT_RING_SIZE_STRIDE +
                            offsetof(struct mt76_queue_regs, cpu_idx);
    if (bar_ofs == fwdl_cpu_ofs && sim->dev_ref && sim->dev_ref->tx_fwdl.desc) {
        sim->wfdma_tx_kicks++;
        uint32_t n = sim->dev_ref->tx_fwdl.ndesc;
        for (uint32_t i = 0; i < n; i++)
            sim->dev_ref->tx_fwdl.desc[i].ctrl |= MT_DMA_CTL_DMA_DONE;
        sim_complete_mcu(sim);
    }

    /* LPCTL clear-own request */
    if (bar_ofs == 0xe0010U && (val & PCIE_LPCR_HOST_CLR_OWN)) {
        sim->lpctl_polls = 0U;
        sim->bar0[bar_ofs / 4U] |= PCIE_LPCR_HOST_OWN_SYNC;
        return;
    }

    sim->bar0[bar_ofs / 4U] = val;
}

static void sim_udelay(void *ctx, uint32_t usec) {
    (void)ctx;
    (void)usec;
}

static void sim_map(struct sim_mt7902 *sim, uint32_t dma, void *ptr, uint32_t len) {
    assert(sim->ndma < 8U);
    sim->dma[sim->ndma].dma = dma;
    sim->dma[sim->ndma].ptr = (uint8_t *)ptr;
    sim->dma[sim->ndma].len = len;
    sim->ndma++;
}

static void *sim_dma_ptr(void *ctx, uint32_t dma_addr, uint32_t len) {
    struct sim_mt7902 *sim = (struct sim_mt7902 *)ctx;
    for (uint32_t i = 0; i < sim->ndma; i++) {
        if (dma_addr >= sim->dma[i].dma &&
            dma_addr + len <= sim->dma[i].dma + sim->dma[i].len)
            return sim->dma[i].ptr + (dma_addr - sim->dma[i].dma);
    }
    return NULL;
}

static void sim_complete_mcu(struct sim_mt7902 *sim) {
    if (!sim->dev_ref || !sim->dev_ref->tx_fwdl.desc || !sim->dev_ref->mcu_tx_buf)
        return;
    const struct mt76_connac2_mcu_txd *txd =
        (const struct mt76_connac2_mcu_txd *)sim->dev_ref->mcu_tx_buf;
    sim->mcu_cmds++;
    sim->last_mcu_cid = txd->cid;

    /* FW_SCATTER chunks are fire-and-forget; only command CIDs return MCU events. */
    if (txd->cid != MCU_CMD_FW_SCATTER &&
        sim->dev_ref->rx_mcu.desc && sim->dev_ref->rx_mcu_buf &&
        sim->dev_ref->rx_mcu.queued > 0U) {
        uint8_t *rx = sim->dev_ref->rx_mcu_buf;
        memset(rx, 0, sim->dev_ref->rx_mcu_buf_len);
        struct mt76_connac2_mcu_rxd *rxd = (struct mt76_connac2_mcu_rxd *)rx;
        rxd->eid = txd->cid;
        rxd->seq = txd->seq;
        uint32_t status = 0U;
        if (txd->cid == MCU_CMD_PATCH_SEM_CONTROL) {
            uint32_t op = 0U;
            memcpy(&op, sim->dev_ref->mcu_tx_buf + sizeof(*txd), sizeof(op));
            status = (op == PATCH_SEM_GET) ? PATCH_NOT_DL_SEM_SUCCESS : 3U;
        }
        memcpy(rx + sizeof(*rxd), &status, sizeof(status));
        uint32_t idx = sim->dev_ref->rx_mcu.tail;
        sim->dev_ref->rx_mcu.desc[idx].ctrl |= MT_DMA_CTL_DMA_DONE;
    }
}

static void put_be32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v >> 24);
    p[1] = (uint8_t)(v >> 16);
    p[2] = (uint8_t)(v >> 8);
    p[3] = (uint8_t)(v);
}

static void put_le32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v);
    p[1] = (uint8_t)(v >> 8);
    p[2] = (uint8_t)(v >> 16);
    p[3] = (uint8_t)(v >> 24);
}

/* ---- Test 1: PCI ID & Acer Aspire A315-24P subsystem matching ---- */
static void test_pci_matching(void) {
    assert(mt7902_pci_match(0x14c3U, 0x7902U));
    assert(!mt7902_pci_match(0x14c3U, 0x7922U));
    assert(!mt7902_pci_match(0x8086U, 0x7902U));
    assert(mt7902_is_acer_a315_24p(0x1a3bU, 0x5524U));
    assert(!mt7902_is_acer_a315_24p(0x1025U, 0x5524U));
    printf("[PASS] test_pci_matching (14c3:7902 + Acer A315-24P 1a3b:5524)\n");
}

/* ---- Test 2: Connac2 Fixed-Map & L1 Dynamic Remap ---- */
static void test_reg_translation(void) {
    struct sim_mt7902 *sim = (struct sim_mt7902 *)calloc(1, sizeof(*sim));
    struct mt7902_dev dev;
    memset(&dev, 0, sizeof(dev));
    dev.bus.rr = sim_rr;
    dev.bus.wr = sim_wr;
    dev.bus.udelay = sim_udelay;
    dev.bus_ctx = sim;

    uint32_t ofs = 0U;
    /* Direct BAR0 register */
    assert(mt7902_reg_translate(&dev, MT_WFDMA0_GLO_CFG, &ofs) == MT7902_OK);
    assert(ofs == 0xd4208U);

    /* Fixed-map register: MT_CONN_ON_LPCTL (0x7c060010 -> 0xe0010) */
    assert(mt7902_reg_translate(&dev, MT_CONN_ON_LPCTL, &ofs) == MT7902_OK);
    assert(ofs == 0xe0010U);

    /* L1 dynamic remap: MT_HW_CHIPID (0x70010200 -> base 0x7001, BAR0 0x40200) */
    assert(mt7902_reg_translate(&dev, MT_HW_CHIPID, &ofs) == MT7902_OK);
    assert(ofs == 0x40200U);
    assert(sim->l1_writes == 1U);
    assert(mt7902_rr(&dev, MT_HW_CHIPID) == 0x00007902U);
    /* Second read in same 64KB window must use cached L1 base without extra write */
    assert(mt7902_rr(&dev, MT_HW_REV) == 0x00008a10U);
    assert(sim->l1_writes == 1U);

    /* Unmapped address must fail cleanly */
    assert(mt7902_reg_translate(&dev, 0x99990000U, &ofs) == MT7902_ERR_UNMAPPED_ADDR);

    free(sim);
    printf("[PASS] test_reg_translation (direct, fixed_map, L1 remap cache, unmapped guard)\n");
}

/* ---- Test 3: MT7902 DMA layout quirks & WFDMA0 descriptor ring math ---- */
static void test_wfdma_ring_math(void) {
    struct mt7902_dma_layout lay;
    mt7902_get_dma_layout(0x7902U, &lay);
    assert(lay.mcu_wm_txq == 15U);
    assert(lay.fwdl_txq == 16U);
    assert(lay.band0_txq == 0U);
    assert(lay.mcu_rx_ring_size == 512U);
    assert(lay.has_mcu_wa == false);

    /* Verify generic MT7921 fallback differs */
    mt7902_get_dma_layout(0x7961U, &lay);
    assert(lay.mcu_wm_txq == 17U);
    assert(lay.mcu_rx_ring_size == 8U);
    assert(lay.has_mcu_wa == true);

    /* Ring wrap-around & full detection on 4-slot ring */
    struct sim_mt7902 *sim = (struct sim_mt7902 *)calloc(1, sizeof(*sim));
    struct mt7902_dev dev;
    memset(&dev, 0, sizeof(dev));
    dev.bus.rr = sim_rr;
    dev.bus.wr = sim_wr;
    dev.bus_ctx = sim;

    struct mt76_desc descs[4];
    struct mt7902_ring ring;
    assert(mt7902_ring_program(&dev, &ring, MT_TX_RING_BASE, 15U, 4U, descs, 0x12340000ULL, false) == MT7902_OK);
    assert(ring.reg_base == MT_TX_RING_BASE + 15U * 0x10U);

    assert(mt7902_ring_enqueue(&dev, &ring, 0x20001000U, 256U, 0U, 0U, true) == MT7902_OK);
    assert(mt7902_ring_enqueue(&dev, &ring, 0x20002000U, 512U, 0x20003000U, 128U, true) == MT7902_OK);
    assert(mt7902_ring_enqueue(&dev, &ring, 0x20004000U, 64U, 0U, 0U, true) == MT7902_OK);
    /* 4-slot ring holds max ndesc-1 = 3 entries */
    assert(mt7902_ring_enqueue(&dev, &ring, 0x20005000U, 64U, 0U, 0U, true) == MT7902_ERR_RING_FULL);

    /* Verify descriptor control encoding */
    assert((descs[0].ctrl & MT_DMA_CTL_DMA_DONE) == 0U);
    assert((descs[0].ctrl & MT_DMA_CTL_LAST_SEC0) != 0U);
    assert(((descs[0].ctrl & MT_DMA_CTL_SD_LEN0) >> 16) == 256U);
    assert((descs[1].ctrl & MT_DMA_CTL_LAST_SEC1) != 0U);
    assert((descs[1].ctrl & MT_DMA_CTL_SD_LEN1) == 128U);

    /* Simulate DMA completion on first 2 descriptors & verify wrap-around */
    descs[0].ctrl |= MT_DMA_CTL_DMA_DONE;
    descs[1].ctrl |= MT_DMA_CTL_DMA_DONE;
    assert(mt7902_ring_reap(&ring, 4U) == 2U);
    assert(ring.queued == 1U && ring.tail == 2U);
    assert(mt7902_ring_enqueue(&dev, &ring, 0x20006000U, 100U, 0U, 0U, true) == MT7902_OK);
    assert(ring.head == 0U); /* wrapped from 3 -> 0 */

    free(sim);
    printf("[PASS] test_wfdma_ring_math (MT7902 quirks TXQ15/RX512/no-WA, wrap-around, reap)\n");
}

/* ---- Test 4: Connac2 ROM Patch & RAM Firmware Parsers ---- */
static void test_firmware_parsers(void) {
    /* Build synthetic valid Connac2 ROM patch with 1 AES-encrypted region */
    uint8_t patch_buf[sizeof(struct mt76_connac2_patch_hdr) +
                      sizeof(struct mt76_connac2_patch_sec) + 5000];
    memset(patch_buf, 0, sizeof(patch_buf));
    struct mt76_connac2_patch_hdr *ph = (struct mt76_connac2_patch_hdr *)patch_buf;
    memcpy(ph->build_date, "20261201120000a", 15);
    memcpy(ph->platform, "7902", 4);
    put_be32((uint8_t *)&ph->hw_sw_ver, 0x00008a10U);
    put_be32((uint8_t *)&ph->patch_ver, 0x00000001U);
    put_be32((uint8_t *)&ph->desc.n_region, 1U);

    struct mt76_connac2_patch_sec *ps =
        (struct mt76_connac2_patch_sec *)(patch_buf + sizeof(*ph));
    uint32_t data_ofs = (uint32_t)(sizeof(*ph) + sizeof(*ps));
    put_be32((uint8_t *)&ps->type, PATCH_SEC_TYPE_INFO);
    put_be32((uint8_t *)&ps->offs, data_ofs);
    put_be32((uint8_t *)&ps->size, 5000U);
    put_be32((uint8_t *)&ps->info.addr, 0x00900000U);
    put_be32((uint8_t *)&ps->info.len, 5000U);
    put_be32((uint8_t *)&ps->info.sec_key_idx, (PATCH_SEC_ENC_TYPE_AES << 24) | 2U);

    struct mt7902_patch_parsed pp;
    assert(mt7902_parse_rom_patch(patch_buf, sizeof(patch_buf), &pp) == MT7902_OK);
    assert(strcmp(pp.platform, "7902") == 0);
    assert(pp.n_regions == 1U);
    assert(pp.regions[0].target_addr == 0x00900000U);
    assert(pp.regions[0].len == 5000U);
    assert((pp.regions[0].dl_mode & DL_MODE_ENCRYPT) != 0U);
    assert(((pp.regions[0].dl_mode & DL_MODE_KEY_IDX_MASK) >> 1) == 2U);

    /* Truncated patch must be rejected */
    assert(mt7902_parse_rom_patch(patch_buf, data_ofs + 100U, &pp) == MT7902_ERR_FW_BOUNDS);

    /* Build synthetic valid Connac2 RAM firmware with 2 regions */
    const uint32_t r0_len = 4096U, r1_len = 2048U;
    size_t fw_total = r0_len + r1_len +
                      2U * sizeof(struct mt76_connac2_fw_region) +
                      sizeof(struct mt76_connac2_fw_trailer);
    uint8_t *fw_buf = (uint8_t *)calloc(1, fw_total);
    struct mt76_connac2_fw_region *regs =
        (struct mt76_connac2_fw_region *)(fw_buf + r0_len + r1_len);
    put_le32((uint8_t *)&regs[0].addr, 0x00400000U);
    put_le32((uint8_t *)&regs[0].len, r0_len);
    regs[0].feature_set = FW_FEATURE_OVERRIDE_ADDR;
    put_le32((uint8_t *)&regs[1].addr, 0x00410000U);
    put_le32((uint8_t *)&regs[1].len, r1_len);
    regs[1].feature_set = FW_FEATURE_SET_ENCRYPT | (1U << 1);

    struct mt76_connac2_fw_trailer *tr =
        (struct mt76_connac2_fw_trailer *)(fw_buf + fw_total - sizeof(*tr));
    tr->chip_id = 0x79U;
    tr->eco_code = 0x02U;
    tr->n_region = 2U;
    tr->format_ver = 2U;
    memcpy(tr->fw_ver, "20261201a", 9);
    memcpy(tr->build_date, "20261201120000", 14);

    struct mt7902_fw_parsed fp;
    assert(mt7902_parse_ram_fw(fw_buf, fw_total, &fp) == MT7902_OK);
    assert(fp.n_regions == 2U);
    assert(fp.has_override_addr && fp.override_addr == 0x00400000U);
    assert(fp.regions[1].file_offset == r0_len);
    assert((fp.regions[1].dl_mode & DL_MODE_ENCRYPT) != 0U);
    assert(fp.regions[0].non_dl == false);
    assert(fp.regions[1].non_dl == false);

    /* Corrupt region length beyond buffer must be rejected */
    put_le32((uint8_t *)&regs[1].len, 999999U);
    assert(mt7902_parse_ram_fw(fw_buf, fw_total, &fp) == MT7902_ERR_FW_BOUNDS);

    free(fw_buf);
    printf("[PASS] test_firmware_parsers (Connac2 ROM patch BE + RAM FW LE + bounds checks)\n");
}

/* ---- Test 5: MCU TXD Framing & Full End-to-End Simulated Hardware Bring-Up ---- */
static void test_mcu_and_hw_init(void) {
    struct sim_mt7902 *sim = (struct sim_mt7902 *)calloc(1, sizeof(*sim));
    struct mt7902_dev dev;
    memset(&dev, 0, sizeof(dev));
    dev.bus.rr = sim_rr;
    dev.bus.wr = sim_wr;
    dev.bus.udelay = sim_udelay;
    dev.bus_ctx = sim;
    sim->dev_ref = &dev;

    /* Test MCU TXD framing */
    uint8_t pkt[128];
    uint32_t sem_payload = PATCH_SEM_GET;
    size_t n = mt7902_mcu_build_txd(&dev, pkt, sizeof(pkt), MCU_CMD_PATCH_SEM_CONTROL,
                                    &sem_payload, sizeof(sem_payload), false);
    assert(n == sizeof(struct mt76_connac2_mcu_txd) + sizeof(sem_payload));
    struct mt76_connac2_mcu_txd *txd = (struct mt76_connac2_mcu_txd *)pkt;
    assert(txd->cid == MCU_CMD_PATCH_SEM_CONTROL);
    assert(txd->pkt_type == MCU_PKT_ID);
    assert(txd->seq == 1U);
    assert(txd->pq_id == MT_TX_MCU_PORT_RX_Q0);

    /* Program FWDL + MCU RX rings and attach bounce buffers for Connac2 MCU download. */
    struct mt76_desc fwdl_descs[MT7902_TX_FWDL_RING_SIZE];
    struct mt76_desc rx_mcu_descs[MT7902_RX_MCU_RING_SIZE];
    uint8_t mcu_tx[8192];
    uint8_t mcu_rx[512];
    assert(mt7902_ring_program(&dev, &dev.tx_fwdl, MT_TX_RING_BASE, MT7902_TXQ_FWDL,
                               MT7902_TX_FWDL_RING_SIZE, fwdl_descs, 0x30000000ULL, false) == MT7902_OK);
    assert(mt7902_ring_program(&dev, &dev.rx_mcu, MT_RX_EVENT_RING_BASE, MT7902_RXQ_MCU_WM,
                               MT7902_RX_MCU_RING_SIZE, rx_mcu_descs, 0x31000000ULL, true) == MT7902_OK);
    mt7902_attach_mcu_bufs(&dev, mcu_tx, 0x32000000U, sizeof(mcu_tx), mcu_rx, 0x33000000U, sizeof(mcu_rx));
    sim_map(sim, 0x32000000U, mcu_tx, sizeof(mcu_tx));
    sim_map(sim, 0x33000000U, mcu_rx, sizeof(mcu_rx));
    dev.bus.dma_ptr = sim_dma_ptr;

    /* Build valid minimal patch (6000 bytes -> 2 FWDL chunks) + RAM FW (5000 bytes -> 2 FWDL chunks) */
    uint8_t patch_buf[sizeof(struct mt76_connac2_patch_hdr) +
                      sizeof(struct mt76_connac2_patch_sec) + 6000];
    memset(patch_buf, 0, sizeof(patch_buf));
    struct mt76_connac2_patch_hdr *ph = (struct mt76_connac2_patch_hdr *)patch_buf;
    put_be32((uint8_t *)&ph->desc.n_region, 1U);
    struct mt76_connac2_patch_sec *ps =
        (struct mt76_connac2_patch_sec *)(patch_buf + sizeof(*ph));
    put_be32((uint8_t *)&ps->type, PATCH_SEC_TYPE_INFO);
    put_be32((uint8_t *)&ps->offs, (uint32_t)(sizeof(*ph) + sizeof(*ps)));
    put_be32((uint8_t *)&ps->size, 6000U);
    put_be32((uint8_t *)&ps->info.addr, 0x00900000U);
    put_be32((uint8_t *)&ps->info.len, 6000U);

    size_t fw_total = 5000U + sizeof(struct mt76_connac2_fw_region) + sizeof(struct mt76_connac2_fw_trailer);
    uint8_t *fw_buf = (uint8_t *)calloc(1, fw_total);
    struct mt76_connac2_fw_region *reg = (struct mt76_connac2_fw_region *)(fw_buf + 5000U);
    put_le32((uint8_t *)&reg->addr, 0x00400000U);
    put_le32((uint8_t *)&reg->len, 5000U);
    struct mt76_connac2_fw_trailer *tr =
        (struct mt76_connac2_fw_trailer *)(fw_buf + fw_total - sizeof(*tr));
    tr->n_region = 1U;

    sim->wfdma_tx_kicks = 0U;
    /* Execute full end-to-end bring-up */
    assert(mt7902_hw_init(&dev, patch_buf, sizeof(patch_buf), fw_buf, fw_total, 0x40000000U) == MT7902_OK);
    assert(dev.drv_owned == true);
    assert(dev.chip_id == 0x7902U);
    assert(dev.layout.mcu_wm_txq == 15U);
    assert(dev.layout.mcu_rx_ring_size == 512U);
    assert(dev.layout.has_mcu_wa == false);
    assert(dev.dma_enabled == true);
    assert(dev.fw_ready == true);
    /* MCU path: sem get/rel, patch start/scatter/finish, ram start/scatter, fw start. */
    assert(sim->mcu_cmds >= 8U);
    assert(sim->wfdma_tx_kicks == sim->mcu_cmds);
    assert(sim->bar0[MT_WFDMA0_HOST_INT_ENA / 4U] != 0U);
    assert(sim->bar0[MT_PCIE_MAC_INT_ENABLE / 4U] == 0xffU);

    /* Clean teardown */
    mt7902_hw_deinit(&dev);
    assert(dev.drv_owned == false);
    assert(dev.dma_enabled == false);
    assert(dev.fw_ready == false);
    assert(sim->bar0[MT_WFDMA0_HOST_INT_ENA / 4U] == 0U);
    assert(sim->bar0[MT_PCIE_MAC_INT_ENABLE / 4U] == 0U);

    free(fw_buf);
    free(sim);
    printf("[PASS] test_mcu_and_hw_init (MCU TXD + full simulated MT7902 bring-up & teardown)\n");
}

/* ---- Test 6: Bluetooth firmware header + USB ID + NON_DL skip ---- */
static void test_bt_and_nondl(void) {
    assert(mt7902_usb_bt_match(0x13d3U, 0x3594U));
    assert(!mt7902_usb_bt_match(0x13d3U, 0x3585U));

    uint8_t bt[2048];
    memset(bt, 0, sizeof(bt));
    memcpy(bt, "20250826211444", 14);
    memcpy(bt + 16, "ALPS", 4);
    assert(mt7902_parse_bt_fw(bt, sizeof(bt)) == MT7902_OK);
    bt[16] = 'X';
    assert(mt7902_parse_bt_fw(bt, sizeof(bt)) == MT7902_ERR_FW_FORMAT);

    /* RAM image with a trailing NON_DL region must parse and mark the flag. */
    const uint32_t r0_len = 128U, r1_len = 32U;
    size_t fw_total = r0_len + r1_len +
                      2U * sizeof(struct mt76_connac2_fw_region) +
                      sizeof(struct mt76_connac2_fw_trailer);
    uint8_t *fw_buf = (uint8_t *)calloc(1, fw_total);
    struct mt76_connac2_fw_region *regs =
        (struct mt76_connac2_fw_region *)(fw_buf + r0_len + r1_len);
    put_le32((uint8_t *)&regs[0].addr, 0x00918400U);
    put_le32((uint8_t *)&regs[0].len, r0_len);
    regs[0].feature_set = FW_FEATURE_OVERRIDE_ADDR | FW_FEATURE_SET_ENCRYPT;
    put_le32((uint8_t *)&regs[1].addr, 0U);
    put_le32((uint8_t *)&regs[1].len, r1_len);
    regs[1].feature_set = FW_FEATURE_NON_DL;
    regs[1].type = 2U;
    struct mt76_connac2_fw_trailer *tr =
        (struct mt76_connac2_fw_trailer *)(fw_buf + fw_total - sizeof(*tr));
    tr->n_region = 2U;
    struct mt7902_fw_parsed fp;
    assert(mt7902_parse_ram_fw(fw_buf, fw_total, &fp) == MT7902_OK);
    assert(fp.regions[1].non_dl == true);
    free(fw_buf);
    printf("[PASS] test_bt_and_nondl (USB 13d3:3594, BT ALPS header, FW_FEATURE_NON_DL)\n");
}

/* ---- Test 7: firmware search without hardcoded author paths ---- */
static void test_fw_search_missing(void) {
    char path[256];
    unsetenv("MT7902_FW_DIR");
    mt7902_status_t st = mt7902_fw_search_paths("definitely-missing-mt7902.bin", path, sizeof(path));
    assert(st == MT7902_ERR_NO_FW);
    printf("[PASS] test_fw_search_missing (no /workspace fallback)\n");
}

int main(void) {
    test_pci_matching();
    test_reg_translation();
    test_wfdma_ring_math();
    test_firmware_parsers();
    test_mcu_and_hw_init();
    test_bt_and_nondl();
    test_fw_search_missing();
    printf("ALL 7 MT7902 HOST UNIT TEST SUITES PASSED!\n");
    return 0;
}
