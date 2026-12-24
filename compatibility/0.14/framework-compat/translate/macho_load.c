#include "omw_a64.h"
#include <stdlib.h>
#include <string.h>

#define MH_MAGIC_64 0xFEEDFACFu
#define FAT_MAGIC 0xCAFEBABEu
#define FAT_CIGAM 0xBEBAFECAu
#define CPU_TYPE_X86_64 0x01000007u
#define CPU_TYPE_ARM64 0x0100000Cu
#define LC_SEGMENT_64 0x19u
#define LC_MAIN 0x80000028u

static uint32_t bswap32(uint32_t x) {
    return (x << 24) | ((x << 8) & 0x00FF0000u) | ((x >> 8) & 0x0000FF00u) | (x >> 24);
}

int omw_macho_extract_slice(const uint8_t *data, size_t len, uint32_t cputype,
                            const uint8_t **slice, size_t *slice_len) {
    if (!data || len < 8 || !slice || !slice_len) return -1;
    uint32_t mag_be = ((uint32_t)data[0] << 24) | ((uint32_t)data[1] << 16) |
                      ((uint32_t)data[2] << 8) | data[3];
    if (mag_be == FAT_MAGIC || mag_be == FAT_CIGAM) {
        int be = mag_be == FAT_MAGIC;
        uint32_t nfat = be ? mag_be : bswap32(*(const uint32_t *)(data + 4));
        nfat = be ? ((uint32_t)data[4] << 24) | ((uint32_t)data[5] << 16) |
                    ((uint32_t)data[6] << 8) | data[7]
                  : *(const uint32_t *)(data + 4);
        for (uint32_t i = 0; i < nfat; i++) {
            size_t off = 8 + (size_t)i * 20;
            if (off + 20 > len) return -1;
            uint32_t ct, foff, fsize;
            if (be) {
                ct = ((uint32_t)data[off] << 24) | ((uint32_t)data[off + 1] << 16) |
                     ((uint32_t)data[off + 2] << 8) | data[off + 3];
                foff = ((uint32_t)data[off + 8] << 24) | ((uint32_t)data[off + 9] << 16) |
                       ((uint32_t)data[off + 10] << 8) | data[off + 11];
                fsize = ((uint32_t)data[off + 12] << 24) | ((uint32_t)data[off + 13] << 16) |
                        ((uint32_t)data[off + 14] << 8) | data[off + 15];
            } else {
                memcpy(&ct, data + off, 4);
                memcpy(&foff, data + off + 8, 4);
                memcpy(&fsize, data + off + 12, 4);
            }
            if (ct == cputype && (size_t)foff + fsize <= len) {
                *slice = data + foff;
                *slice_len = fsize;
                return 0;
            }
        }
        return -1;
    }
    uint32_t magic;
    memcpy(&magic, data, 4);
    if (magic != MH_MAGIC_64 || len < 32) return -1;
    uint32_t ct;
    memcpy(&ct, data + 4, 4);
    if (ct != cputype) return -1;
    *slice = data;
    *slice_len = len;
    return 0;
}

int omw_macho_classify(const uint8_t *data, size_t len, omw_macho_kind *out) {
    if (!data || !out || len < 8) return -1;
    memset(out, 0, sizeof(*out));
    const uint8_t *x86 = NULL, *arm = NULL;
    size_t x86n = 0, armn = 0;
    uint32_t mag_be = ((uint32_t)data[0] << 24) | ((uint32_t)data[1] << 16) |
                      ((uint32_t)data[2] << 8) | data[3];
    if (mag_be == FAT_MAGIC || mag_be == FAT_CIGAM) out->is_fat = 1;
    if (omw_macho_extract_slice(data, len, CPU_TYPE_X86_64, &x86, &x86n) == 0) out->has_x86_64_slice = 1;
    if (omw_macho_extract_slice(data, len, CPU_TYPE_ARM64, &arm, &armn) == 0) out->has_arm64_slice = 1;
    const uint8_t *use = arm ? arm : x86;
    size_t usen = arm ? armn : x86n;
    if (!use || usen < 32) return -1;
    memcpy(&out->cputype, use + 4, 4);
    memcpy(&out->filetype, use + 12, 4);
    out->is_arm64 = out->cputype == CPU_TYPE_ARM64;
    out->is_x86_64 = out->cputype == CPU_TYPE_X86_64;
    uint32_t ncmds;
    memcpy(&ncmds, use + 16, 4);
    size_t off = 32;
    for (uint32_t i = 0; i < ncmds && off + 8 <= usen; i++) {
        uint32_t cmd, sz;
        memcpy(&cmd, use + off, 4);
        memcpy(&sz, use + off + 4, 4);
        if (sz < 8 || off + sz > usen) break;
        if (cmd == LC_MAIN && sz >= 16) {
            uint64_t entryoff;
            memcpy(&entryoff, use + off + 8, 8);
            out->entry = entryoff; /* file offset; loader converts using TEXT vmaddr */
        }
        off += sz;
    }
    return 0;
}

/* Expose LC_SEGMENT walker for the loader. */
int omw_macho_foreach_segment(const uint8_t *data, size_t len,
                              void (*fn)(const char *name, uint64_t vmaddr, uint64_t vmsize,
                                         uint64_t fileoff, uint64_t filesize, void *ctx),
                              void *ctx) {
    if (!data || len < 32) return -1;
    uint32_t ncmds;
    memcpy(&ncmds, data + 16, 4);
    size_t off = 32;
    for (uint32_t i = 0; i < ncmds && off + 8 <= len; i++) {
        uint32_t cmd, sz;
        memcpy(&cmd, data + off, 4);
        memcpy(&sz, data + off + 4, 4);
        if (sz < 8 || off + sz > len) break;
        if (cmd == LC_SEGMENT_64 && sz >= 72) {
            char name[17];
            memcpy(name, data + off + 8, 16);
            name[16] = 0;
            uint64_t vmaddr, vmsize, fileoff, filesize;
            memcpy(&vmaddr, data + off + 24, 8);
            memcpy(&vmsize, data + off + 32, 8);
            memcpy(&fileoff, data + off + 40, 8);
            memcpy(&filesize, data + off + 48, 8);
            fn(name, vmaddr, vmsize, fileoff, filesize, ctx);
        }
        off += sz;
    }
    return 0;
}
