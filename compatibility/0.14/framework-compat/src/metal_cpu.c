#include "omw_compat.h"
#include <stdlib.h>
#include <string.h>

struct omw_mtl_device { char name[64]; };
struct omw_mtl_buffer { size_t length; uint8_t *data; };
struct omw_mtl_queue { omw_mtl_device *dev; };

omw_mtl_device *omw_mtl_device_create(void) {
    omw_mtl_device *d = calloc(1, sizeof(*d));
    if (d) strcpy(d->name, "OpenMac CPU Metal Device");
    return d;
}
void omw_mtl_device_destroy(omw_mtl_device *dev) { free(dev); }
const char *omw_mtl_device_name(const omw_mtl_device *dev) { return dev ? dev->name : ""; }

omw_mtl_buffer *omw_mtl_buffer_create(omw_mtl_device *dev, size_t length) {
    if (!dev || !length) return NULL;
    omw_mtl_buffer *b = calloc(1, sizeof(*b));
    if (!b) return NULL;
    b->length = length;
    b->data = calloc(1, length);
    if (!b->data) { free(b); return NULL; }
    return b;
}
void omw_mtl_buffer_destroy(omw_mtl_buffer *buf) {
    if (!buf) return;
    free(buf->data);
    free(buf);
}
void *omw_mtl_buffer_contents(omw_mtl_buffer *buf) { return buf ? buf->data : NULL; }
size_t omw_mtl_buffer_length(const omw_mtl_buffer *buf) { return buf ? buf->length : 0; }

omw_mtl_queue *omw_mtl_queue_create(omw_mtl_device *dev) {
    if (!dev) return NULL;
    omw_mtl_queue *q = calloc(1, sizeof(*q));
    if (q) q->dev = dev;
    return q;
}
void omw_mtl_queue_destroy(omw_mtl_queue *q) { free(q); }

int omw_mtl_blit_copy(omw_mtl_queue *q, omw_mtl_buffer *src, omw_mtl_buffer *dst, size_t n) {
    if (!q || !src || !dst) return -1;
    if (n > src->length || n > dst->length) return -1;
    memcpy(dst->data, src->data, n);
    return 0;
}
