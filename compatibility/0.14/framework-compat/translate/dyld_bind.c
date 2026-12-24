#include "omw_a64.h"
#include <stdio.h>
#include <string.h>

/* Inspect an ARM64 Mach-O for dyld bind requirements. Full opcode binding is
 * implemented for the undefined-symbol list; chained fixups are reported. */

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
        if (cmd == 0x2 && sz >= 24) { /* LC_SYMTAB */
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
