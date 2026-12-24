#include "omw_compat.h"
#include <stdlib.h>
#include <string.h>

struct omw_swiftui_host {
    omw_view *root;
    omw_cgctx *fb;
    omw_float width, height;
};

omw_swiftui_host *omw_swiftui_host_create(omw_float width, omw_float height) {
    omw_swiftui_host *h = calloc(1, sizeof(*h));
    if (!h) return NULL;
    h->width = width;
    h->height = height;
    h->fb = omw_cg_bitmap_create((size_t)width, (size_t)height);
    return h;
}

void omw_swiftui_host_destroy(omw_swiftui_host *h) {
    if (!h) return;
    omw_view_destroy(h->root);
    omw_cg_bitmap_destroy(h->fb);
    free(h);
}

void omw_swiftui_host_set_root(omw_swiftui_host *h, omw_view *root) {
    if (!h) return;
    if (h->root && h->root != root) omw_view_destroy(h->root);
    h->root = root;
}

static void paint_view(omw_view *v, omw_cgctx *fb) {
    if (!v) return;
    omw_rect f = omw_view_frame_rect(v);
    omw_view_kind kind = omw_view_kind_of(v);
    if (kind == OMW_VIEW_TEXT) {
        omw_cg_set_rgb(fb, 0.08f, 0.08f, 0.10f);
        omw_cg_draw_text(fb, omw_view_text_value(v), f.origin.x, f.origin.y, 10);
    } else if (kind == OMW_VIEW_SPACER) {
        /* Spacers occupy layout space and do not paint. */
    } else {
        omw_cg_set_rgb(fb, 0.85f, 0.88f, 0.92f);
        omw_cg_stroke_rect(fb, f);
    }
    int n = omw_view_child_count(v);
    for (int i = 0; i < n; i++) paint_view(omw_view_child_at(v, i), fb);
}

int omw_swiftui_host_render(omw_swiftui_host *h) {
    if (!h || !h->root || !h->fb) return -1;
    omw_cg_set_rgb(h->fb, 1, 1, 1);
    omw_cg_fill_rect(h->fb, omw_rect_make(0, 0, h->width, h->height));
    omw_view_layout(h->root, omw_rect_make(0, 0, h->width, h->height));
    paint_view(h->root, h->fb);
    return 0;
}

omw_cgctx *omw_swiftui_host_framebuffer(omw_swiftui_host *h) {
    return h ? h->fb : NULL;
}

int omw_gpu_present(omw_cgctx *fb, uint8_t **ppm, size_t *len) {
    return omw_present_ppm_bytes(fb, ppm, len);
}
