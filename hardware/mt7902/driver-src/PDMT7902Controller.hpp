/* SPDX-License-Identifier: BSD-3-Clause-Clear */
/*
 * PDMT7902Controller - PureDarwin / XNU IOKit PCIe Driver for MediaTek MT7902 (14c3:7902)
 *
 * Targets PureDarwin 2026.12 (XNU 12377 / Darwin 25.5.0) IOPCIFamily + IONetworkingFamily.
 * NOTE: PureDarwin does not ship Apple's proprietary IO80211Family/Skywalk.
 * This native IOKit driver subclasses IOEthernetController for PCIe bring-up, WFDMA0 ring
 * management, firmware loading, and raw frame transport. For full 802.11ax/WPA2 + wifiutil
 * integration on PureDarwin, see fbsdkpi-port/ (PDFBSDmt7902 over fbsdkpi + net80211).
 */

#ifndef PD_MT7902_CONTROLLER_HPP
#define PD_MT7902_CONTROLLER_HPP

#include <IOKit/IOLib.h>
#include <IOKit/IOBufferMemoryDescriptor.h>
#include <IOKit/IOInterruptEventSource.h>
#include <IOKit/IOMemoryMap.h>
#include <IOKit/IOWorkLoop.h>
#include <IOKit/pci/IOPCIDevice.h>
#include <IOKit/network/IOEthernetController.h>
#include <IOKit/network/IOEthernetInterface.h>

#include "mt7902_hw.h"

class PDMT7902Controller : public IOEthernetController {
    OSDeclareDefaultStructors(PDMT7902Controller);

public:
    bool init(OSDictionary *properties) override;
    void free() override;
    IOService *probe(IOService *provider, SInt32 *score) override;
    bool start(IOService *provider) override;
    void stop(IOService *provider) override;

    /* IOEthernetController overrides */
    IOReturn enable(IONetworkInterface *netif) override;
    IOReturn disable(IONetworkInterface *netif) override;
    UInt32   outputPacket(mbuf_t m, void *param) override;
    IOReturn getHardwareAddress(IOEthernetAddress *addr) override;
    IOReturn setPromiscuousMode(bool active) override;
    IOReturn setMulticastMode(bool active) override;
    const OSString *newVendorString() const override;
    const OSString *newModelString() const override;

private:
    IOPCIDevice              *fPciDevice;
    IOMemoryMap              *fBar0Map;
    volatile uint8_t         *fMmioBase;
    IOByteCount               fMmioLength;
    IOWorkLoop               *fWorkLoop;
    IOInterruptEventSource   *fInterruptSrc;
    IOEthernetInterface      *fNetIf;

    /* DMA descriptor ring buffers (32-bit physical address mask per mt7921/pci.c) */
    IOBufferMemoryDescriptor *fTxBand0Mem;
    IOBufferMemoryDescriptor *fTxMcuWmMem;
    IOBufferMemoryDescriptor *fTxFwdlMem;
    IOBufferMemoryDescriptor *fRxMcuMem;
    IOBufferMemoryDescriptor *fRxDataMem;
    IOBufferMemoryDescriptor *fFwdlScratchMem;
    IOBufferMemoryDescriptor *fMcuTxMem;
    IOBufferMemoryDescriptor *fMcuRxMem;

    struct mt7902_dev         fHw;
    bool                      fAttached;

    bool allocateRings();
    void releaseRings();
    bool setupInterrupts();
    void handleInterrupt(IOInterruptEventSource *src, int count);

    static uint32_t busRead32(void *ctx, uint32_t bar_offset);
    static void     busWrite32(void *ctx, uint32_t bar_offset, uint32_t val);
    static void     busUdelay(void *ctx, uint32_t usec);
    static void     interruptTrampoline(OSObject *owner, IOInterruptEventSource *src, int count);
};

#endif /* PD_MT7902_CONTROLLER_HPP */
