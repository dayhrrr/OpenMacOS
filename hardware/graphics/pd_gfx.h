/* SPDX-License-Identifier: BSD-3-Clause-Clear */
/*
 * OpenMac hardware graphics helpers for PureDarwin / Argon.
 * Radeon 610M on Acer Aspire A315-24P is PCI 1002:1506 (Mendocino, gfx1036).
 * PureDarwin already ships amdgpu + Mendocino firmware; this core classifies
 * the display path and provides a damage-tracked software compositor used when
 * the GPU path is unavailable (QEMU UEFI GOP / llvmpipe).
 */
#ifndef PD_GFX_H
#define PD_GFX_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define PD_PCI_VENDOR_AMDGPU            0x1002U
#define PD_PCI_DEVICE_RADEON_610M       0x1506U
#define PD_PCI_DEVICE_RADEON_HDMI_AUDIO 0x1640U
#define PD_ACER_A315_24P_SUBVEN         0x1025U
#define PD_ACER_A315_24P_SUBDEV         0x1654U

typedef enum {
    PD_GFX_PATH_UNKNOWN = 0,
    PD_GFX_PATH_UEFI_GOP = 1,     /* firmware framebuffer, no GPU driver */
    PD_GFX_PATH_LLVMPIPE = 2,     /* Mesa software GL/Vulkan */
    PD_GFX_PATH_AMDGPU = 3,       /* hardware amdgpu, firmware present */
    PD_GFX_PATH_AMDGPU_NOFW = 4,  /* device matched but firmware missing */
} pd_gfx_path_t;

struct pd_pci_id {
    uint16_t vendor;
    uint16_t device;
    uint16_t subvendor;
    uint16_t subdevice;
};

struct pd_damage {
    int x, y, w, h;
    bool empty;
};

struct pd_compositor {
    uint32_t width;
    uint32_t height;
    uint32_t stride_px;
    uint32_t *front;
    uint32_t *back;
    struct pd_damage damage;
    uint32_t frames;
    uint32_t pixels_copied;
};

bool pd_gfx_is_radeon_610m(const struct pd_pci_id *id);
bool pd_gfx_is_acer_a315_24p_gpu(const struct pd_pci_id *id);
pd_gfx_path_t pd_gfx_classify(bool pci_610m, bool amdgpu_bound, bool firmware_present,
                              bool software_gl);
const char *pd_gfx_path_name(pd_gfx_path_t path);

void pd_damage_reset(struct pd_damage *d);
void pd_damage_add(struct pd_damage *d, int x, int y, int w, int h,
                   uint32_t fb_w, uint32_t fb_h);

int  pd_compositor_init(struct pd_compositor *c, uint32_t width, uint32_t height,
                        uint32_t *front, uint32_t *back);
void pd_compositor_fill(struct pd_compositor *c, uint32_t argb);
void pd_compositor_blit(struct pd_compositor *c, const uint32_t *src,
                        uint32_t src_stride, int dx, int dy, int w, int h);
uint32_t pd_compositor_present(struct pd_compositor *c);

#ifdef __cplusplus
}
#endif

#endif /* PD_GFX_H */
