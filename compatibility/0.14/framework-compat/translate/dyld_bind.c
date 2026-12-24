#include "omw_a64.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int omw_dyld_list_undefined(const uint8_t *data, size_t len, char *out, size_t cap) {
    const uint8_t *slice = NULL;
    size_t slen = 0;
    if (omw_macho_extract_slice(data, len, 0x0100000Cu, &slice, &slen) != 0 &&
        omw_macho_extract_slice(data, len, 0x01000007u, &slice, &slen) != 0) {
        return -1;
    }
    if (slen < 32) return -1;
    uint32_t ncmds;
    memcpy(&ncmds, slice + 16, 4);
    size_t off = 32;
    uint32_t symoff = 0, nsyms = 0, stroff = 0, strsize = 0;
    int has_chained = 0, has_dyldinfo = 0;
    for (uint32_t i = 0; i < ncmds && off + 8 <= slen; i++) {
        uint32_t cmd, sz;
        memcpy(&cmd, slice + off, 4);
        memcpy(&sz, slice + off + 4, 4);
        if (sz < 8 || off + sz > slen) break;
        if (cmd == 0x2 && sz >= 24) {
            memcpy(&symoff, slice + off + 8, 4);
            memcpy(&nsyms, slice + off + 12, 4);
            memcpy(&stroff, slice + off + 16, 4);
            memcpy(&strsize, slice + off + 20, 4);
        } else if (cmd == 0x22 || cmd == 0x80000022) {
            has_dyldinfo = 1;
        } else if (cmd == 0x80000034) {
            has_chained = 1;
        }
        off += sz;
    }
    size_t n = 0;
    if (out && cap) out[0] = 0;
    int undef = 0;
    if (symoff && stroff && nsyms && stroff + strsize <= slen) {
        for (uint32_t i = 0; i < nsyms; i++) {
            size_t so = symoff + (size_t)i * 16;
            if (so + 16 > slen) break;
            uint32_t n_strx;
            memcpy(&n_strx, slice + so, 4);
            uint8_t n_type = slice[so + 4];
            if ((n_type & 0x0e) != 0) continue;
            if (n_strx >= strsize) continue;
            const char *name = (const char *)(slice + stroff + n_strx);
            undef++;
            if (out && n + strlen(name) + 2 < cap) {
                n += (size_t)snprintf(out + n, cap - n, "%s\n", name);
            }
        }
    }
    if (out && cap) {
        snprintf(out + n, cap - n, "# undef=%d dyldinfo=%d chained=%d\n", undef, has_dyldinfo, has_chained);
    }
    return undef;
}

/* Apply DYLD_CHAINED_PTR_64 fixups. resolver(name) returns the runtime address. */
int omw_dyld_apply_chained(uint8_t *image, size_t len, uint64_t slide,
                           uint64_t (*resolver)(const char *name, void *ctx), void *ctx) {
    if (!image || len < 32) return -1;
    uint32_t ncmds;
    memcpy(&ncmds, image + 16, 4);
    size_t off = 32;
    uint32_t dataoff = 0, datasize = 0;
    for (uint32_t i = 0; i < ncmds && off + 8 <= len; i++) {
        uint32_t cmd, sz;
        memcpy(&cmd, image + off, 4);
        memcpy(&sz, image + off + 4, 4);
        if (sz < 8 || off + sz > len) break;
        if (cmd == 0x80000034 && sz >= 16) {
            memcpy(&dataoff, image + off + 8, 4);
            memcpy(&datasize, image + off + 12, 4);
        }
        off += sz;
    }
    if (!dataoff || dataoff + datasize > len) return 0; /* nothing to do */
    uint8_t *blob = image + dataoff;
    uint32_t starts_offset, imports_offset, symbols_offset, imports_count, imports_format;
    memcpy(&starts_offset, blob + 4, 4);
    memcpy(&imports_offset, blob + 8, 4);
    memcpy(&symbols_offset, blob + 12, 4);
    memcpy(&imports_count, blob + 16, 4);
    memcpy(&imports_format, blob + 20, 4);
    uint8_t *starts = blob + starts_offset;
    uint32_t seg_count;
    memcpy(&seg_count, starts, 4);
    int applied = 0;
    for (uint32_t s = 0; s < seg_count; s++) {
        uint32_t info_off;
        memcpy(&info_off, starts + 4 + s * 4, 4);
        if (!info_off) continue;
        uint8_t *info = starts + info_off;
        uint16_t page_size, pointer_format, page_count;
        uint64_t segment_offset;
        memcpy(&page_size, info + 4, 2);
        memcpy(&pointer_format, info + 6, 2);
        memcpy(&segment_offset, info + 8, 8);
        memcpy(&page_count, info + 20, 2);
        if (pointer_format != 2 && pointer_format != 6) continue; /* PTR_64 / PTR_64_OFFSET */
        for (uint16_t p = 0; p < page_count; p++) {
            uint16_t page_start;
            memcpy(&page_start, info + 22 + p * 2, 2);
            if (page_start == 0xFFFF) continue;
            uint64_t loc = segment_offset + (uint64_t)p * page_size + page_start;
            for (int guard = 0; guard < 4096; guard++) {
                if (loc + 8 > len) break;
                uint64_t raw;
                memcpy(&raw, image + loc, 8);
                int bind = (int)(raw >> 63);
                uint32_t next = (uint32_t)((raw >> 51) & 0xFFF);
                uint64_t value;
                if (bind) {
                    uint32_t ordinal = (uint32_t)(raw & 0xFFFFFF);
                    const char *name = "";
                    if (ordinal < imports_count && imports_format == 1) {
                        uint32_t imp;
                        memcpy(&imp, blob + imports_offset + ordinal * 4, 4);
                        uint32_t name_off = imp >> 9;
                        name = (const char *)(blob + symbols_offset + name_off);
                    }
                    value = resolver ? resolver(name, ctx) : 0;
                } else {
                    uint64_t target = raw & 0x7FFFFFFFFFFULL; /* 43 bits? use 36+high8 */
                    uint64_t tgt36 = raw & 0xFFFFFFFFFULL;
                    uint64_t high8 = (raw >> 36) & 0xFF;
                    target = tgt36 | (high8 << 56);
                    if (pointer_format == 6) value = slide + target;
                    else value = target + slide;
                    /* Prefer the 36-bit target used by PTR_64. */
                    value = (pointer_format == 6 ? slide : 0x100000000ULL) + tgt36;
                    (void)target;
                }
                memcpy(image + loc, &value, 8);
                applied++;
                if (next == 0) break;
                loc += (uint64_t)next * 4;
            }
        }
    }
    return applied;
}
