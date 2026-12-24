#include "omw_compat.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int omw_present_layers(omw_layer *root, omw_cgctx *fb) {
    if (!root || !fb) return -1;
    omw_rect f = omw_layer_frame(root);
    float op = omw_layer_presentation_opacity(root);
    if (op <= 0) return 0;
    omw_cg_set_rgb(fb, 0.2f * op, 0.4f * op, 0.8f * op);
    omw_cg_fill_rect(fb, f);
    omw_cg_set_rgb(fb, 1, 1, 1);
    const char *name = omw_layer_name(root);
    if (name && name[0]) omw_cg_draw_text(fb, name, f.origin.x + 4, f.origin.y + 4, 7);
    for (size_t i = 0; i < omw_layer_sublayer_count(root); i++) {
        omw_present_layers(omw_layer_sublayer_at(root, i), fb);
    }
    return 0;
}

int omw_present_ppm_bytes(omw_cgctx *fb, uint8_t **out, size_t *len) {
    if (!fb || !out || !len) return -1;
    size_t w = omw_cg_bitmap_width(fb), h = omw_cg_bitmap_height(fb);
    char hdr[64];
    int n = snprintf(hdr, sizeof(hdr), "P6\n%zu %zu\n255\n", w, h);
    size_t total = (size_t)n + w * h * 3;
    uint8_t *buf = malloc(total);
    if (!buf) return -1;
    memcpy(buf, hdr, (size_t)n);
    uint8_t *px = omw_cg_bitmap_pixels(fb);
    uint8_t *dst = buf + n;
    for (size_t i = 0; i < w * h; i++) {
        dst[i * 3 + 0] = px[i * 4 + 0];
        dst[i * 3 + 1] = px[i * 4 + 1];
        dst[i * 3 + 2] = px[i * 4 + 2];
    }
    *out = buf;
    *len = total;
    return 0;
}
