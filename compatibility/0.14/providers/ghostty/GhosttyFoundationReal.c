// GhosttyFoundationReal.c — Real x86_64 Swift ABI implementations for Ghostty 1.4.0 Foundation functions
#include <stdint.h>
#include <stddef.h>

typedef struct { uint64_t w0; uint64_t w1; } SwiftString;

extern SwiftString swift_string_from_cstr(const char *cstr) __asm__("_$sSS7cStringSSSPys4Int8VG_tcfC");

int64_t pd_swift_string_utf8_len(const SwiftString *s) {
    if (!s) return 0;
    uint64_t w0 = s->w0;
    uint64_t w1 = s->w1;
    if ((w1 & 0x2000000000000000ULL) != 0) {
        return (int64_t)((w1 >> 56) & 0x0FULL);
    }
    return (int64_t)(w0 & 0x0000FFFFFFFFFFFFULL);
}

SwiftString pd_swift_string_from_cstr_opt(const char *cstr, const void *encoding) {
    (void)encoding;
    if (!cstr) {
        SwiftString nilStr = { 0, 0 };
        return nilStr;
    }
    return swift_string_from_cstr(cstr);
}
