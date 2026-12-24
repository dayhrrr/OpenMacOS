#include "omw_compat.h"
#include <stdlib.h>
#include <string.h>

struct omw_cgctx {
    size_t w, h;
    uint8_t *px;
    uint8_t r, g, b;
};

omw_cgctx *omw_cg_bitmap_create(size_t width, size_t height) {
    if (!width || !height) return NULL;
    omw_cgctx *c = calloc(1, sizeof(*c));
    if (!c) return NULL;
    c->w = width;
    c->h = height;
    c->px = calloc(width * height * 4, 1);
    if (!c->px) { free(c); return NULL; }
    for (size_t i = 0; i < width * height; i++) c->px[i * 4 + 3] = 255;
    c->r = c->g = c->b = 0;
    return c;
}

void omw_cg_bitmap_destroy(omw_cgctx *ctx) {
    if (!ctx) return;
    free(ctx->px);
    free(ctx);
}

uint8_t *omw_cg_bitmap_pixels(omw_cgctx *ctx) { return ctx ? ctx->px : NULL; }
size_t omw_cg_bitmap_width(const omw_cgctx *ctx) { return ctx ? ctx->w : 0; }
size_t omw_cg_bitmap_height(const omw_cgctx *ctx) { return ctx ? ctx->h : 0; }

void omw_cg_set_rgb(omw_cgctx *ctx, float r, float g, float b) {
    if (!ctx) return;
    ctx->r = (uint8_t)(r * 255.0f);
    ctx->g = (uint8_t)(g * 255.0f);
    ctx->b = (uint8_t)(b * 255.0f);
}

static void put(omw_cgctx *ctx, int x, int y) {
    if (!ctx || x < 0 || y < 0 || (size_t)x >= ctx->w || (size_t)y >= ctx->h) return;
    uint8_t *p = ctx->px + ((size_t)y * ctx->w + (size_t)x) * 4;
    p[0] = ctx->r; p[1] = ctx->g; p[2] = ctx->b; p[3] = 255;
}

void omw_cg_fill_rect(omw_cgctx *ctx, omw_rect r) {
    if (!ctx) return;
    r = omw_rect_standardize(r);
    int x0 = (int)r.origin.x, y0 = (int)r.origin.y;
    int x1 = (int)(r.origin.x + r.size.width), y1 = (int)(r.origin.y + r.size.height);
    for (int y = y0; y < y1; y++)
        for (int x = x0; x < x1; x++)
            put(ctx, x, y);
}

void omw_cg_stroke_rect(omw_cgctx *ctx, omw_rect r) {
    if (!ctx) return;
    r = omw_rect_standardize(r);
    int x0 = (int)r.origin.x, y0 = (int)r.origin.y;
    int x1 = (int)(r.origin.x + r.size.width) - 1, y1 = (int)(r.origin.y + r.size.height) - 1;
    for (int x = x0; x <= x1; x++) { put(ctx, x, y0); put(ctx, x, y1); }
    for (int y = y0; y <= y1; y++) { put(ctx, x0, y); put(ctx, x1, y); }
}

/* 5x7 bitmap font for ASCII 32-90. Public-domain style glyphs. */
static const uint8_t FONT[59][7] = {
    {0,0,0,0,0,0,0}, /* space */
    {4,4,4,4,0,4,0},
    {10,10,0,0,0,0,0},
    {10,31,10,31,10,0,0},
    {4,15,20,14,5,30,4},
    {25,26,4,8,11,19,0},
    {8,20,8,21,18,13,0},
    {4,4,0,0,0,0,0},
    {2,4,8,8,8,4,2},
    {8,4,2,2,2,4,8},
    {0,10,4,31,4,10,0},
    {0,4,4,31,4,4,0},
    {0,0,0,0,4,4,8},
    {0,0,0,31,0,0,0},
    {0,0,0,0,0,4,0},
    {1,2,4,8,16,0,0},
    {14,17,19,21,25,14,0},
    {4,12,4,4,4,14,0},
    {14,17,1,6,8,31,0},
    {14,17,1,6,1,17,14},
    {2,6,10,18,31,2,0},
    {31,16,30,1,1,17,14},
    {6,8,16,30,17,17,14},
    {31,1,2,4,8,8,0},
    {14,17,17,14,17,17,14},
    {14,17,17,15,1,2,12},
    {0,4,0,0,4,0,0},
    {0,4,0,0,4,4,8},
    {2,4,8,16,8,4,2},
    {0,0,31,0,31,0,0},
    {8,4,2,1,2,4,8},
    {14,17,1,2,4,0,4},
    {14,17,23,21,23,16,14},
    {14,17,17,31,17,17,0},
    {30,17,17,30,17,17,30},
    {14,17,16,16,16,17,14},
    {30,17,17,17,17,17,30},
    {31,16,16,30,16,16,31},
    {31,16,16,30,16,16,16},
    {14,17,16,19,17,17,14},
    {17,17,17,31,17,17,17},
    {14,4,4,4,4,4,14},
    {1,1,1,1,17,17,14},
    {17,18,20,24,20,18,17},
    {16,16,16,16,16,16,31},
    {17,27,21,21,17,17,17},
    {17,25,21,19,17,17,17},
    {14,17,17,17,17,17,14},
    {30,17,17,30,16,16,16},
    {14,17,17,17,21,18,13},
    {30,17,17,30,20,18,17},
    {14,17,16,14,1,17,14},
    {31,4,4,4,4,4,4},
    {17,17,17,17,17,17,14},
    {17,17,17,17,17,10,4},
    {17,17,17,21,21,21,10},
    {17,17,10,4,10,17,17},
    {17,17,10,4,4,4,4},
    {31,1,2,4,8,16,31},
};

void omw_cg_draw_text(omw_cgctx *ctx, const char *text, omw_float x, omw_float y, omw_float size) {
    if (!ctx || !text) return;
    int scale = (int)(size / 7.0);
    if (scale < 1) scale = 1;
    int cx = (int)x, cy = (int)y;
    for (const unsigned char *p = (const unsigned char *)text; *p; p++) {
        unsigned char ch = *p;
        if (ch >= 'a' && ch <= 'z') ch = (unsigned char)(ch - 32);
        int idx = (ch >= 32 && ch <= 90) ? ch - 32 : 0;
        for (int row = 0; row < 7; row++) {
            uint8_t bits = FONT[idx][row];
            for (int col = 0; col < 5; col++) {
                if (bits & (1 << (4 - col))) {
                    for (int sy = 0; sy < scale; sy++)
                        for (int sx = 0; sx < scale; sx++)
                            put(ctx, cx + col * scale + sx, cy + row * scale + sy);
                }
            }
        }
        cx += 6 * scale;
    }
}
