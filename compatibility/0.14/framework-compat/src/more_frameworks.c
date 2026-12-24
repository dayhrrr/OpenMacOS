#include "omw_compat.h"
#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int omw_nl_detect_language(const char *text, char *lang_out, size_t cap) {
    if (!text || !lang_out || cap < 3) return -1;
    int ascii = 0, latin = 0, cjk = 0, cyr = 0, total = 0;
    for (const unsigned char *p = (const unsigned char *)text; *p; ) {
        total++;
        if (*p < 0x80) { ascii++; p++; }
        else if ((*p & 0xE0) == 0xC0) { latin++; p += 2; }
        else if (*p >= 0xE4 && *p <= 0xE9) { cjk++; p += 3; }
        else if (*p == 0xD0 || *p == 0xD1) { cyr++; p += 2; }
        else { p++; }
    }
    const char *lang = "en";
    if (cjk * 2 > total) lang = "zh";
    else if (cyr * 2 > total) lang = "ru";
    else if (strstr(text, " the ") || strstr(text, "The ")) lang = "en";
    else if (strstr(text, " el ") || strstr(text, " la ")) lang = "es";
    strncpy(lang_out, lang, cap - 1);
    lang_out[cap - 1] = 0;
    (void)ascii; (void)latin;
    return 0;
}

int omw_nl_tokenize(const char *text, char *tokens_out, size_t cap) {
    if (!text || !tokens_out || cap == 0) return -1;
    size_t n = 0;
    int in = 0;
    for (const unsigned char *p = (const unsigned char *)text; *p && n + 1 < cap; p++) {
        if (isalnum(*p)) {
            tokens_out[n++] = (char)*p;
            in = 1;
        } else if (in) {
            tokens_out[n++] = ' ';
            in = 0;
        }
    }
    if (n && tokens_out[n - 1] == ' ') n--;
    tokens_out[n] = 0;
    return (int)n;
}

int omw_data_detect(const char *text, char *out, size_t cap) {
    if (!text || !out || cap == 0) return -1;
    out[0] = 0;
    size_t n = 0;
    const char *p = text;
    while (*p && n + 8 < cap) {
        if (!strncmp(p, "http://", 7) || !strncmp(p, "https://", 8)) {
            const char *e = p;
            while (*e && !isspace((unsigned char)*e)) e++;
            n += (size_t)snprintf(out + n, cap - n, "url:%.*s;", (int)(e - p), p);
            p = e;
            continue;
        }
        if (strchr(p, '@') && (isalnum((unsigned char)*p) || *p == '.')) {
            const char *s = p;
            while (s > text && (isalnum((unsigned char)s[-1]) || s[-1] == '.' || s[-1] == '_' || s[-1] == '-')) s--;
            const char *e = p;
            while (*e && (isalnum((unsigned char)*e) || *e == '.' || *e == '_' || *e == '-' || *e == '@')) e++;
            if (strchr(s, '@') && strchr(s, '.'))
                n += (size_t)snprintf(out + n, cap - n, "email:%.*s;", (int)(e - s), s);
            p = e;
            continue;
        }
        p++;
    }
    return 0;
}

int omw_ql_thumbnail_rgba(const char *path_or_uti, const uint8_t *data, size_t len,
                          uint8_t *rgba, size_t width, size_t height) {
    (void)path_or_uti;
    if (!rgba || !width || !height) return -1;
    omw_cgctx *ctx = omw_cg_bitmap_create(width, height);
    if (!ctx) return -1;
    omw_cg_set_rgb(ctx, 0.95f, 0.95f, 0.97f);
    omw_cg_fill_rect(ctx, omw_rect_make(0, 0, (omw_float)width, (omw_float)height));
    if (data && len >= 5 && memcmp(data, "%PDF-", 5) == 0) {
        omw_pdf *pdf = omw_pdf_open_mem(data, len);
        if (pdf) {
            omw_pdf_render_page(pdf, 0, ctx);
            omw_pdf_close(pdf);
        }
    } else if (data && len >= 8 && data[0] == 0x89 && data[1] == 'P') {
        omw_cg_set_rgb(ctx, 0.2f, 0.5f, 0.9f);
        omw_cg_fill_rect(ctx, omw_rect_make(4, 4, (omw_float)width - 8, (omw_float)height - 8));
        omw_cg_set_rgb(ctx, 1, 1, 1);
        omw_cg_draw_text(ctx, "PNG", 8, 8, 14);
    } else {
        omw_cg_set_rgb(ctx, 0.2f, 0.2f, 0.2f);
        omw_cg_draw_text(ctx, "DOC", 8, 8, 14);
    }
    memcpy(rgba, omw_cg_bitmap_pixels(ctx), width * height * 4);
    omw_cg_bitmap_destroy(ctx);
    return 0;
}

int omw_icc_parse(const uint8_t *data, size_t len, omw_icc_info *out) {
    if (!data || !out || len < 128) return -1;
    memset(out, 0, sizeof(*out));
    out->size = ((uint32_t)data[0] << 24) | ((uint32_t)data[1] << 16) | ((uint32_t)data[2] << 8) | data[3];
    out->version = ((uint32_t)data[8] << 24) | ((uint32_t)data[9] << 16) | ((uint32_t)data[10] << 8) | data[11];
    memcpy(out->magic, data + 36, 4);
    out->magic[4] = 0;
    memcpy(out->color_space, data + 16, 4);
    out->color_space[4] = 0;
    return memcmp(out->magic, "acsp", 4) == 0 ? 0 : -1;
}

int omw_motion_accelerometer(omw_accel *out) {
    if (!out) return -1;
    out->available = false;
    out->x = out->y = out->z = 0;
    return 0;
}

int omw_telephony_available(void) { return 0; }

struct omw_gk_rng { uint64_t s; };
omw_gk_rng *omw_gk_rng_create(uint64_t seed) {
    omw_gk_rng *r = malloc(sizeof(*r));
    if (r) r->s = seed ? seed : 0x9e3779b97f4a7c15ULL;
    return r;
}
void omw_gk_rng_destroy(omw_gk_rng *rng) { free(rng); }
uint64_t omw_gk_rng_next(omw_gk_rng *rng) {
    if (!rng) return 0;
    uint64_t x = rng->s;
    x ^= x >> 12; x ^= x << 25; x ^= x >> 27;
    rng->s = x;
    return x * 0x2545F4914F6CDD1DULL;
}
int omw_gk_rng_int(omw_gk_rng *rng, int lo, int hi) {
    if (hi <= lo) return lo;
    return lo + (int)(omw_gk_rng_next(rng) % (uint64_t)(hi - lo + 1));
}

static uint64_t g_bgtask = 1;
int omw_bgtask_begin(const char *name, uint64_t *token) {
    if (!name || !token) return -1;
    *token = g_bgtask++;
    return 0;
}
int omw_bgtask_end(uint64_t token) { return token ? 0 : -1; }

#define MAX_NOTE 32
static char g_note_title[MAX_NOTE][64];
static int g_notes = 0;
int omw_notify_post(const char *title, const char *body) {
    (void)body;
    if (!title || g_notes >= MAX_NOTE) return -1;
    strncpy(g_note_title[g_notes], title, 63);
    g_notes++;
    return 0;
}
int omw_notify_count(void) { return g_notes; }
const char *omw_notify_title_at(int index) {
    if (index < 0 || index >= g_notes) return "";
    return g_note_title[index];
}
