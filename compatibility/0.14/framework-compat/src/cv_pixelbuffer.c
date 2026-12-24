#include "omw_compat.h"
#include <stdlib.h>

struct omw_cvpixel {
    size_t width, height, bpp, bpr;
    uint8_t *data;
    int locked;
};

omw_cvpixel *omw_cvpixel_create(size_t width, size_t height, size_t bytes_per_pixel) {
    if (!width || !height || !bytes_per_pixel) return NULL;
    omw_cvpixel *b = calloc(1, sizeof(*b));
    if (!b) return NULL;
    b->width = width;
    b->height = height;
    b->bpp = bytes_per_pixel;
    b->bpr = width * bytes_per_pixel;
    b->data = calloc(b->bpr * height, 1);
    if (!b->data) { free(b); return NULL; }
    return b;
}

void omw_cvpixel_destroy(omw_cvpixel *buf) {
    if (!buf) return;
    free(buf->data);
    free(buf);
}

void *omw_cvpixel_base(omw_cvpixel *buf) { return buf ? buf->data : NULL; }
size_t omw_cvpixel_width(const omw_cvpixel *buf) { return buf ? buf->width : 0; }
size_t omw_cvpixel_height(const omw_cvpixel *buf) { return buf ? buf->height : 0; }
size_t omw_cvpixel_bytes_per_row(const omw_cvpixel *buf) { return buf ? buf->bpr : 0; }
int omw_cvpixel_lock(omw_cvpixel *buf) { if (!buf) return -1; buf->locked++; return 0; }
int omw_cvpixel_unlock(omw_cvpixel *buf) { if (!buf || buf->locked <= 0) return -1; buf->locked--; return 0; }
