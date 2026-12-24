/* SPDX-License-Identifier: BSD-3-Clause-Clear */
#include "pd_gfx.h"
#include <string.h>

bool pd_gfx_is_radeon_610m(const struct pd_pci_id *id) {
    return id && id->vendor == PD_PCI_VENDOR_AMDGPU &&
           id->device == PD_PCI_DEVICE_RADEON_610M;
}

bool pd_gfx_is_acer_a315_24p_gpu(const struct pd_pci_id *id) {
    return pd_gfx_is_radeon_610m(id) &&
           id->subvendor == PD_ACER_A315_24P_SUBVEN &&
           id->subdevice == PD_ACER_A315_24P_SUBDEV;
}

pd_gfx_path_t pd_gfx_classify(bool pci_610m, bool amdgpu_bound, bool firmware_present,
                              bool software_gl) {
    if (pci_610m && amdgpu_bound && firmware_present)
        return PD_GFX_PATH_AMDGPU;
    if (pci_610m && !firmware_present)
        return PD_GFX_PATH_AMDGPU_NOFW;
    if (software_gl)
        return PD_GFX_PATH_LLVMPIPE;
    if (!pci_610m)
        return PD_GFX_PATH_UEFI_GOP;
    return PD_GFX_PATH_UNKNOWN;
}

const char *pd_gfx_path_name(pd_gfx_path_t path) {
    switch (path) {
    case PD_GFX_PATH_UEFI_GOP: return "uefi-gop";
    case PD_GFX_PATH_LLVMPIPE: return "llvmpipe";
    case PD_GFX_PATH_AMDGPU: return "amdgpu";
    case PD_GFX_PATH_AMDGPU_NOFW: return "amdgpu-missing-firmware";
    default: return "unknown";
    }
}

void pd_damage_reset(struct pd_damage *d) {
    if (!d)
        return;
    d->x = d->y = d->w = d->h = 0;
    d->empty = true;
}

void pd_damage_add(struct pd_damage *d, int x, int y, int w, int h,
                   uint32_t fb_w, uint32_t fb_h) {
    if (!d || w <= 0 || h <= 0)
        return;
    if (x < 0) { w += x; x = 0; }
    if (y < 0) { h += y; y = 0; }
    if (x >= (int)fb_w || y >= (int)fb_h)
        return;
    if (x + w > (int)fb_w) w = (int)fb_w - x;
    if (y + h > (int)fb_h) h = (int)fb_h - y;
    if (w <= 0 || h <= 0)
        return;
    if (d->empty) {
        d->x = x; d->y = y; d->w = w; d->h = h; d->empty = false;
        return;
    }
    int x2 = d->x + d->w;
    int y2 = d->y + d->h;
    int nx2 = x + w;
    int ny2 = y + h;
    if (x < d->x) d->x = x;
    if (y < d->y) d->y = y;
    if (nx2 > x2) x2 = nx2;
    if (ny2 > y2) y2 = ny2;
    d->w = x2 - d->x;
    d->h = y2 - d->y;
}

int pd_compositor_init(struct pd_compositor *c, uint32_t width, uint32_t height,
                       uint32_t *front, uint32_t *back) {
    if (!c || !front || !back || width == 0 || height == 0)
        return -1;
    memset(c, 0, sizeof(*c));
    c->width = width;
    c->height = height;
    c->stride_px = width;
    c->front = front;
    c->back = back;
    pd_damage_reset(&c->damage);
    return 0;
}

void pd_compositor_fill(struct pd_compositor *c, uint32_t argb) {
    if (!c || !c->back)
        return;
    uint32_t n = c->width * c->height;
    for (uint32_t i = 0; i < n; i++)
        c->back[i] = argb;
    pd_damage_add(&c->damage, 0, 0, (int)c->width, (int)c->height, c->width, c->height);
}

void pd_compositor_blit(struct pd_compositor *c, const uint32_t *src,
                        uint32_t src_stride, int dx, int dy, int w, int h) {
    if (!c || !c->back || !src || w <= 0 || h <= 0)
        return;
    for (int row = 0; row < h; row++) {
        int y = dy + row;
        if (y < 0 || y >= (int)c->height)
            continue;
        for (int col = 0; col < w; col++) {
            int x = dx + col;
            if (x < 0 || x >= (int)c->width)
                continue;
            c->back[y * (int)c->stride_px + x] = src[row * (int)src_stride + col];
        }
    }
    pd_damage_add(&c->damage, dx, dy, w, h, c->width, c->height);
}

uint32_t pd_compositor_present(struct pd_compositor *c) {
    if (!c || !c->front || !c->back || c->damage.empty)
        return 0;
    uint32_t copied = 0;
    for (int row = 0; row < c->damage.h; row++) {
        uint32_t *dst = c->front + (c->damage.y + row) * (int)c->stride_px + c->damage.x;
        uint32_t *src = c->back  + (c->damage.y + row) * (int)c->stride_px + c->damage.x;
        memcpy(dst, src, (size_t)c->damage.w * sizeof(uint32_t));
        copied += (uint32_t)c->damage.w;
    }
    c->frames++;
    c->pixels_copied += copied;
    pd_damage_reset(&c->damage);
    return copied;
}
