#include "omw_compat.h"
#include <string.h>

static int utf8_len(unsigned char c) {
    if (c < 0x80) return 1;
    if ((c & 0xE0) == 0xC0) return 2;
    if ((c & 0xF0) == 0xE0) return 3;
    if ((c & 0xF8) == 0xF0) return 4;
    return 1;
}

omw_float omw_text_advance(const char *utf8, omw_float font_size) {
    if (!utf8) return 0;
    omw_float w = 0;
    for (const unsigned char *p = (const unsigned char *)utf8; *p; ) {
        int n = utf8_len(*p);
        /* Average Latin advance ~0.5em; CJK ~1.0em. */
        w += (n >= 3 ? 1.0 : 0.5) * font_size;
        p += n;
    }
    return w;
}

int omw_text_layout(const omw_text_layout_in *in, omw_text_layout_out *out) {
    if (!in || !out || !in->text) return -1;
    omw_float font = in->font_size > 0 ? in->font_size : 12;
    omw_float maxw = in->max_width > 0 ? in->max_width : 1e9;
    omw_float lh = in->line_height > 0 ? in->line_height : font * 1.2;
    size_t glyphs = 0, lines = 1;
    omw_float x = 0, used_w = 0;
    for (const unsigned char *p = (const unsigned char *)in->text; *p; ) {
        int n = utf8_len(*p);
        glyphs++;
        if (*p == '\n') {
            if (x > used_w) used_w = x;
            x = 0;
            lines++;
            p += n;
            continue;
        }
        omw_float adv = (n >= 3 ? 1.0 : 0.5) * font;
        if (x > 0 && x + adv > maxw) {
            if (x > used_w) used_w = x;
            x = 0;
            lines++;
        }
        x += adv;
        p += n;
    }
    if (x > used_w) used_w = x;
    out->line_count = lines;
    out->glyph_count = glyphs;
    out->used_width = used_w;
    out->used_height = lines * lh;
    return 0;
}
