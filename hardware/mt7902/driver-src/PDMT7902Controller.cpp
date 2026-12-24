/* SPDX-License-Identifier: BSD-3-Clause-Clear */
/*
 * PDMT7902Controller - PureDarwin / XNU IOKit PCIe Driver Implementation.
 */

#include "PDMT7902Controller.hpp"

#define super IOEthernetController
OSDefineMetaClassAndStructors(PDMT7902Controller, IOEthernetController);

uint32_t PDMT7902Controller::busRead32(void *ctx, uint32_t bar_offset) {
    auto *self = static_cast<PDMT7902Controller *>(ctx);
    if (!self->fMmioBase || bar_offset + sizeof(uint32_t) > self->fMmioLength)
        return 0xffffffffU;
    return OSReadLittleInt32(self->fMmioBase, bar_offset);
}

void PDMT7902Controller::busWrite32(void *ctx, uint32_t bar_offset, uint32_t val) {
    auto *self = static_cast<PDMT7902Controller *>(ctx);
    if (!self->fMmioBase || bar_offset + sizeof(uint32_t) > self->fMmioLength)
        return;
    OSWriteLittleInt32(self->fMmioBase, bar_offset, val);
}

void PDMT7902Controller::busUdelay(void *ctx, uint32_t usec) {
    (void)ctx;
    IODelay(usec);
}

bool PDMT7902Controller::init(OSDictionary *properties) {
    if (!super::init(properties))
        return false;

    fPciDevice = nullptr;
    fBar0Map = nullptr;
    fMmioBase = nullptr;
    fMmioLength = 0;
    fWorkLoop = nullptr;
    fInterruptSrc = nullptr;
    fNetIf = nullptr;
    fTxBand0Mem = nullptr;
    fTxMcuWmMem = nullptr;
    fTxFwdlMem = nullptr;
    fRxMcuMem = nullptr;
    fRxDataMem = nullptr;
    fFwdlScratchMem = nullptr;
    fMcuTxMem = nullptr;
    fMcuRxMem = nullptr;
    fAttached = false;
    memset(&fHw, 0, sizeof(fHw));
    return true;
}

void PDMT7902Controller::free() {
    releaseRings();
    OSSafeReleaseNULL(fInterruptSrc);
    OSSafeReleaseNULL(fBar0Map);
    super::free();
}

IOService *PDMT7902Controller::probe(IOService *provider, SInt32 *score) {
    auto *pci = OSDynamicCast(IOPCIDevice, provider);
    if (!pci)
        return nullptr;

    uint16_t vendor = pci->configRead16(kIOPCIConfigVendorID);
    uint16_t device = pci->configRead16(kIOPCIConfigDeviceID);
    if (!mt7902_pci_match(vendor, device))
        return nullptr;

    uint16_t subven = pci->configRead16(kIOPCIConfigSubSystemVendorID);
    uint16_t subdev = pci->configRead16(kIOPCIConfigSubSystemID);
    IOLog("PDMT7902: matched MediaTek MT7902 (%04x:%04x subsys %04x:%04x%s)\n",
          vendor, device, subven, subdev,
          mt7902_is_acer_a315_24p(subven, subdev) ? " [Acer Aspire A315-24P]" : "");

    if (score)
        *score = 6000;
    return this;
}

bool PDMT7902Controller::allocateRings() {
    auto allocRing = [](uint32_t ndesc) -> IOBufferMemoryDescriptor * {
        IOByteCount bytes = (IOByteCount)ndesc * sizeof(struct mt76_desc);
        return IOBufferMemoryDescriptor::inTaskWithPhysicalMask(
            kernel_task,
            kIODirectionInOut | kIOMemoryPhysicallyContiguous,
            bytes,
            0x00000000fffff000ULL /* 32-bit DMA mask, page-aligned */);
    };

    fTxBand0Mem = allocRing(MT7902_TX_RING_SIZE);
    fTxMcuWmMem = allocRing(MT7902_TX_MCU_RING_SIZE);
    fTxFwdlMem  = allocRing(MT7902_TX_FWDL_RING_SIZE);
    fRxMcuMem   = allocRing(MT7902_RX_MCU_RING_SIZE);
    fRxDataMem  = allocRing(MT7902_RX_DATA_RING_SIZE);
    fFwdlScratchMem = IOBufferMemoryDescriptor::inTaskWithPhysicalMask(
        kernel_task,
        kIODirectionOut | kIOMemoryPhysicallyContiguous,
        256 * 1024,
        0x00000000fffff000ULL);

    fMcuTxMem = IOBufferMemoryDescriptor::inTaskWithPhysicalMask(
        kernel_task, kIODirectionOut | kIOMemoryPhysicallyContiguous,
        8192, 0x00000000fffff000ULL);
    fMcuRxMem = IOBufferMemoryDescriptor::inTaskWithPhysicalMask(
        kernel_task, kIODirectionIn | kIOMemoryPhysicallyContiguous,
        2048, 0x00000000fffff000ULL);

    if (!fTxBand0Mem || !fTxMcuWmMem || !fTxFwdlMem ||
        !fRxMcuMem || !fRxDataMem || !fFwdlScratchMem ||
        !fMcuTxMem || !fMcuRxMem) {
        releaseRings();
        return false;
    }

    fMcuTxMem->prepare();
    fMcuRxMem->prepare();
    mt7902_attach_mcu_bufs(&fHw,
                           static_cast<uint8_t *>(fMcuTxMem->getBytesNoCopy()),
                           (uint32_t)fMcuTxMem->getPhysicalAddress(),
                           8192,
                           static_cast<uint8_t *>(fMcuRxMem->getBytesNoCopy()),
                           (uint32_t)fMcuRxMem->getPhysicalAddress(),
                           2048);

    mt7902_get_dma_layout(MT_CHIP_ID_MT7902, &fHw.layout);

    auto prog = [&](IOBufferMemoryDescriptor *mem, struct mt7902_ring *ring,
                    uint32_t base, uint32_t hw_idx, uint32_t ndesc, bool is_rx) -> bool {
        mem->prepare();
        auto *desc = static_cast<struct mt76_desc *>(mem->getBytesNoCopy());
        uint64_t dma = mem->getPhysicalAddress();
        return mt7902_ring_program(&fHw, ring, base, hw_idx, ndesc, desc, dma, is_rx) == MT7902_OK;
    };

    return prog(fTxBand0Mem, &fHw.tx_band0, MT_TX_RING_BASE, fHw.layout.band0_txq, MT7902_TX_RING_SIZE, false) &&
           prog(fTxMcuWmMem, &fHw.tx_mcu_wm, MT_TX_RING_BASE, fHw.layout.mcu_wm_txq, MT7902_TX_MCU_RING_SIZE, false) &&
           prog(fTxFwdlMem,  &fHw.tx_fwdl,  MT_TX_RING_BASE, fHw.layout.fwdl_txq,  MT7902_TX_FWDL_RING_SIZE, false) &&
           prog(fRxMcuMem,   &fHw.rx_mcu,   MT_RX_EVENT_RING_BASE, MT7902_RXQ_MCU_WM, fHw.layout.mcu_rx_ring_size, true) &&
           prog(fRxDataMem,  &fHw.rx_data,  MT_RX_DATA_RING_BASE,  MT7902_RXQ_BAND0,  MT7902_RX_DATA_RING_SIZE, true);
}

void PDMT7902Controller::releaseRings() {
    auto rel = [](IOBufferMemoryDescriptor *&m) {
        if (m) {
            m->complete();
            m->release();
            m = nullptr;
        }
    };
    rel(fTxBand0Mem);
    rel(fTxMcuWmMem);
    rel(fTxFwdlMem);
    rel(fRxMcuMem);
    rel(fRxDataMem);
    rel(fFwdlScratchMem);
    rel(fMcuTxMem);
    rel(fMcuRxMem);
}

void PDMT7902Controller::interruptTrampoline(OSObject *owner, IOInterruptEventSource *src, int count) {
    auto *self = OSDynamicCast(PDMT7902Controller, owner);
    if (self)
        self->handleInterrupt(src, count);
}

void PDMT7902Controller::handleInterrupt(IOInterruptEventSource *src, int count) {
    (void)src;
    (void)count;
    uint32_t sta = mt7902_rr(&fHw, MT_WFDMA0_HOST_INT_STA);
    if (sta == 0U || sta == 0xffffffffU)
        return;

    /* Acknowledge WFDMA0 interrupt status bits */
    mt7902_wr(&fHw, MT_WFDMA0_HOST_INT_STA, sta);

    if (sta & MT_INT_TX_DONE_FWDL)
        (void)mt7902_ring_reap(&fHw.tx_fwdl, 32U);
    if (sta & MT_INT_TX_DONE_BAND0)
        (void)mt7902_ring_reap(&fHw.tx_band0, 64U);
    if (sta & MT_INT_RX_DONE_WM)
        (void)mt7902_ring_reap(&fHw.rx_mcu, 32U);
    if (sta & MT_INT_RX_DONE_DATA)
        (void)mt7902_ring_reap(&fHw.rx_data, 64U);
}

bool PDMT7902Controller::setupInterrupts() {
    fWorkLoop = getWorkLoop();
    if (!fWorkLoop)
        return false;

    int msiIndex = 0;
    for (int i = 0; ; i++) {
        int type = 0;
        if (fPciDevice->getInterruptType(i, &type) != kIOReturnSuccess)
            break;
        if (type & kIOInterruptTypePCIMessaged) {
            msiIndex = i;
            break;
        }
    }

    fInterruptSrc = IOInterruptEventSource::interruptEventSource(
        this,
        &PDMT7902Controller::interruptTrampoline,
        fPciDevice,
        msiIndex);
    if (!fInterruptSrc)
        return false;

    if (fWorkLoop->addEventSource(fInterruptSrc) != kIOReturnSuccess) {
        OSSafeReleaseNULL(fInterruptSrc);
        return false;
    }
    fInterruptSrc->enable();
    return true;
}

bool PDMT7902Controller::start(IOService *provider) {
    if (!super::start(provider))
        return false;

    fPciDevice = OSDynamicCast(IOPCIDevice, provider);
    if (!fPciDevice || !fPciDevice->open(this))
        return false;

    fPciDevice->setMemoryEnable(true);
    fPciDevice->setBusMasterEnable(true);

    fBar0Map = fPciDevice->mapDeviceMemoryWithRegister(kIOPCIConfigBaseAddress0);
    if (!fBar0Map) {
        IOLog("PDMT7902: failed to map PCIe BAR0\n");
        fPciDevice->close(this);
        return false;
    }

    fMmioBase = reinterpret_cast<volatile uint8_t *>(fBar0Map->getVirtualAddress());
    fMmioLength = fBar0Map->getLength();

    fHw.bus.rr = &PDMT7902Controller::busRead32;
    fHw.bus.wr = &PDMT7902Controller::busWrite32;
    fHw.bus.udelay = &PDMT7902Controller::busUdelay;
    fHw.bus.dma_ptr = nullptr;
    fHw.bus_ctx = this;

    if (!allocateRings() || !setupInterrupts()) {
        stop(provider);
        return false;
    }

    mt7902_status_t probe = mt7902_hw_probe(&fHw);
    if (probe != MT7902_OK) {
        IOLog("PDMT7902: hardware probe failed (%d)\n", (int)probe);
        stop(provider);
        return false;
    }

    /*
     * Firmware blobs live in /Library/Firmware/mediatek and are not bundled.
     * Full MCU download runs from mt7902_hw_init() once a kernel firmware
     * helper supplies the patch + WM images. Probe-only success still publishes
     * chip ID so pd-radio-check / ioreg can see the matched device.
     */
    IOLog("PDMT7902: BAR0 mapped (%llu bytes), chip=0x%04x rev=0x%08x TXQ_MCU_WM=%u RX_MCU=%u\n",
          (unsigned long long)fMmioLength, fHw.chip_id, fHw.hw_rev,
          fHw.layout.mcu_wm_txq, fHw.layout.mcu_rx_ring_size);

    if (!attachInterface(reinterpret_cast<IONetworkInterface **>(&fNetIf), true)) {
        stop(provider);
        return false;
    }
    fAttached = true;
    return true;
}

void PDMT7902Controller::stop(IOService *provider) {
    if (fAttached && fNetIf) {
        detachInterface(fNetIf);
        OSSafeReleaseNULL(fNetIf);
        fAttached = false;
    }
    mt7902_hw_deinit(&fHw);
    if (fInterruptSrc && fWorkLoop) {
        fInterruptSrc->disable();
        fWorkLoop->removeEventSource(fInterruptSrc);
    }
    OSSafeReleaseNULL(fInterruptSrc);
    releaseRings();
    OSSafeReleaseNULL(fBar0Map);
    fMmioBase = nullptr;
    if (fPciDevice) {
        fPciDevice->close(this);
        fPciDevice = nullptr;
    }
    super::stop(provider);
}

IOReturn PDMT7902Controller::enable(IONetworkInterface *netif) {
    (void)netif;
    setLinkStatus(kIONetworkLinkValid);
    return kIOReturnSuccess;
}

IOReturn PDMT7902Controller::disable(IONetworkInterface *netif) {
    (void)netif;
    setLinkStatus(kIONetworkLinkValid);
    return kIOReturnSuccess;
}

UInt32 PDMT7902Controller::outputPacket(mbuf_t m, void *param) {
    (void)param;
    /* Placeholder until 802.11 encapsulation / net80211 TX path is wired */
    freePacket(m);
    return kIOReturnOutputDropped;
}

IOReturn PDMT7902Controller::getHardwareAddress(IOEthernetAddress *addr) {
    if (!addr)
        return kIOReturnBadArgument;
    /* Temporary locally-administered MAC until EEPROM/EFUSE read via MCU is wired */
    static const uint8_t kFallbackMac[6] = { 0x02, 0x14, 0xc3, 0x79, 0x02, 0x01 };
    memcpy(addr->bytes, kFallbackMac, sizeof(kFallbackMac));
    return kIOReturnSuccess;
}

IOReturn PDMT7902Controller::setPromiscuousMode(bool active) {
    (void)active;
    return kIOReturnSuccess;
}

IOReturn PDMT7902Controller::setMulticastMode(bool active) {
    (void)active;
    return kIOReturnSuccess;
}

const OSString *PDMT7902Controller::newVendorString() const {
    return OSString::withCString("MediaTek Inc.");
}

const OSString *PDMT7902Controller::newModelString() const {
    return OSString::withCString("MT7902 802.11ax PCIe Wireless (Filogic 310)");
}
