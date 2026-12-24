#include <stddef.h>
#include <stdint.h>
#include <string.h>

typedef struct vImage_Buffer {
    void *data;
    unsigned long height;
    unsigned long width;
    size_t rowBytes;
} vImage_Buffer;

typedef long vImage_Error;
typedef uint32_t vImage_Flags;
typedef unsigned long vImagePixelCount;

enum {
    kvImageNoError = 0,
    kvImageNullPointerArgument = -21772,
    kvImageBufferSizeMismatch = -21766,
};

vImage_Error vImagePremultiplyData_RGBA8888(const vImage_Buffer *src, const vImage_Buffer *dest, vImage_Flags flags) {
    (void)flags;
    if (!src || !dest || !src->data || !dest->data) return kvImageNullPointerArgument;
    unsigned long h = src->height < dest->height ? src->height : dest->height;
    unsigned long w = src->width < dest->width ? src->width : dest->width;
    for (unsigned long y = 0; y < h; y++) {
        const uint8_t *s = (const uint8_t *)src->data + y * src->rowBytes;
        uint8_t *d = (uint8_t *)dest->data + y * dest->rowBytes;
        for (unsigned long x = 0; x < w; x++) {
            uint32_t a = s[x * 4 + 3];
            d[x * 4 + 0] = (uint8_t)((s[x * 4 + 0] * a + 127) / 255);
            d[x * 4 + 1] = (uint8_t)((s[x * 4 + 1] * a + 127) / 255);
            d[x * 4 + 2] = (uint8_t)((s[x * 4 + 2] * a + 127) / 255);
            d[x * 4 + 3] = (uint8_t)a;
        }
    }
    return kvImageNoError;
}

vImage_Error vImageUnpremultiplyData_RGBA8888(const vImage_Buffer *src, const vImage_Buffer *dest, vImage_Flags flags) {
    (void)flags;
    if (!src || !dest || !src->data || !dest->data) return kvImageNullPointerArgument;
    unsigned long h = src->height < dest->height ? src->height : dest->height;
    unsigned long w = src->width < dest->width ? src->width : dest->width;
    for (unsigned long y = 0; y < h; y++) {
        const uint8_t *s = (const uint8_t *)src->data + y * src->rowBytes;
        uint8_t *d = (uint8_t *)dest->data + y * dest->rowBytes;
        for (unsigned long x = 0; x < w; x++) {
            uint32_t a = s[x * 4 + 3];
            if (a == 0) {
                d[x * 4 + 0] = 0;
                d[x * 4 + 1] = 0;
                d[x * 4 + 2] = 0;
                d[x * 4 + 3] = 0;
            } else {
                uint32_t r = (s[x * 4 + 0] * 255 + (a >> 1)) / a;
                uint32_t g = (s[x * 4 + 1] * 255 + (a >> 1)) / a;
                uint32_t b = (s[x * 4 + 2] * 255 + (a >> 1)) / a;
                d[x * 4 + 0] = (uint8_t)(r > 255 ? 255 : r);
                d[x * 4 + 1] = (uint8_t)(g > 255 ? 255 : g);
                d[x * 4 + 2] = (uint8_t)(b > 255 ? 255 : b);
                d[x * 4 + 3] = (uint8_t)a;
            }
        }
    }
    return kvImageNoError;
}

vImage_Error vImageVerticalReflect_ARGB8888(const vImage_Buffer *src, const vImage_Buffer *dest, vImage_Flags flags) {
    (void)flags;
    if (!src || !dest || !src->data || !dest->data) return kvImageNullPointerArgument;
    unsigned long h = src->height < dest->height ? src->height : dest->height;
    size_t row = (src->width < dest->width ? src->width : dest->width) * 4;
    for (unsigned long y = 0; y < h; y++) {
        const uint8_t *s = (const uint8_t *)src->data + (h - 1 - y) * src->rowBytes;
        uint8_t *d = (uint8_t *)dest->data + y * dest->rowBytes;
        memmove(d, s, row);
    }
    return kvImageNoError;
}

vImage_Error vImageHistogramCalculation_ARGB8888(const vImage_Buffer *src, vImagePixelCount *histogram[4], vImage_Flags flags) {
    (void)flags;
    if (!src || !src->data || !histogram) return kvImageNullPointerArgument;
    for (int c = 0; c < 4; c++) {
        if (histogram[c]) memset(histogram[c], 0, 256 * sizeof(vImagePixelCount));
    }
    for (unsigned long y = 0; y < src->height; y++) {
        const uint8_t *row = (const uint8_t *)src->data + y * src->rowBytes;
        for (unsigned long x = 0; x < src->width; x++) {
            for (int c = 0; c < 4; c++) {
                if (histogram[c]) histogram[c][row[x * 4 + c]]++;
            }
        }
    }
    return kvImageNoError;
}

vImage_Error vImageBoxConvolve_ARGB8888(
    const vImage_Buffer *src,
    const vImage_Buffer *dest,
    void *tempBuffer,
    vImagePixelCount srcOffsetToROI_X,
    vImagePixelCount srcOffsetToROI_Y,
    uint32_t kernel_height,
    uint32_t kernel_width,
    const uint8_t backgroundColor[4],
    vImage_Flags flags
) {
    (void)tempBuffer;
    (void)backgroundColor;
    if (flags & 0x40) return 0; /* kvImageGetTempBufferSize */
    if (!src || !dest || !src->data || !dest->data) return kvImageNullPointerArgument;
    int kh = (int)(kernel_height ? kernel_height : 1);
    int kw = (int)(kernel_width ? kernel_width : 1);
    int ry = kh / 2, rx = kw / 2;
    for (unsigned long y = 0; y < dest->height; y++) {
        uint8_t *d = (uint8_t *)dest->data + y * dest->rowBytes;
        for (unsigned long x = 0; x < dest->width; x++) {
            uint32_t acc[4] = {0, 0, 0, 0};
            uint32_t cnt = 0;
            for (int ky = -ry; ky <= ry; ky++) {
                long sy = (long)(y + srcOffsetToROI_Y) + ky;
                if (sy < 0) sy = 0;
                if ((unsigned long)sy >= src->height) sy = (long)src->height - 1;
                const uint8_t *srow = (const uint8_t *)src->data + (unsigned long)sy * src->rowBytes;
                for (int kx = -rx; kx <= rx; kx++) {
                    long sx = (long)(x + srcOffsetToROI_X) + kx;
                    if (sx < 0) sx = 0;
                    if ((unsigned long)sx >= src->width) sx = (long)src->width - 1;
                    for (int c = 0; c < 4; c++) acc[c] += srow[(unsigned long)sx * 4 + c];
                    cnt++;
                }
            }
            for (int c = 0; c < 4; c++) d[x * 4 + c] = (uint8_t)(cnt ? acc[c] / cnt : 0);
        }
    }
    return kvImageNoError;
}

vImage_Error vImageDilate_ARGBFFFF(
    const vImage_Buffer *src,
    const vImage_Buffer *dest,
    vImagePixelCount srcOffsetToROI_X,
    vImagePixelCount srcOffsetToROI_Y,
    const float *kernel,
    vImagePixelCount kernel_height,
    vImagePixelCount kernel_width,
    vImage_Flags flags
) {
    (void)kernel;
    (void)kernel_height;
    (void)kernel_width;
    (void)flags;
    if (!src || !dest || !src->data || !dest->data) return kvImageNullPointerArgument;
    unsigned long h = dest->height;
    unsigned long w = dest->width;
    for (unsigned long y = 0; y < h; y++) {
        unsigned long sy = y + srcOffsetToROI_Y;
        if (sy >= src->height) sy = src->height - 1;
        const float *s = (const float *)((const uint8_t *)src->data + sy * src->rowBytes);
        float *d = (float *)((uint8_t *)dest->data + y * dest->rowBytes);
        for (unsigned long x = 0; x < w; x++) {
            unsigned long sx = x + srcOffsetToROI_X;
            if (sx >= src->width) sx = src->width - 1;
            for (int c = 0; c < 4; c++) d[x * 4 + c] = s[sx * 4 + c];
        }
    }
    return kvImageNoError;
}

/* 128-bit and 256-bit unsigned integer arithmetic (vBigNum) */
typedef struct { uint32_t s[4]; } vU128;
typedef struct { uint32_t s[8]; } vU256;

void vU128FullMultiply(const vU128 *a, const vU128 *b, vU256 *product) {
    uint64_t res[8] = {0};
    for (int i = 0; i < 4; i++) {
        uint64_t carry = 0;
        for (int j = 0; j < 4; j++) {
            uint64_t cur = res[i + j] + (uint64_t)a->s[i] * (uint64_t)b->s[j] + carry;
            res[i + j] = cur & 0xFFFFFFFFULL;
            carry = cur >> 32;
        }
        res[i + 4] += carry;
    }
    for (int i = 0; i < 8; i++) product->s[i] = (uint32_t)res[i];
}

void vU256Add(const vU256 *a, const vU256 *b, vU256 *sum) {
    uint64_t carry = 0;
    for (int i = 0; i < 8; i++) {
        uint64_t cur = (uint64_t)a->s[i] + (uint64_t)b->s[i] + carry;
        sum->s[i] = (uint32_t)(cur & 0xFFFFFFFFULL);
        carry = cur >> 32;
    }
}

void vU256Divide(const vU256 *a, const vU256 *b, vU256 *quotient, vU256 *remainder) {
    vU256 q = {{0}}, r = {{0}};
    int is_zero = 1;
    for (int i = 0; i < 8; i++) if (b->s[i]) { is_zero = 0; break; }
    if (!is_zero) {
        for (int bit = 255; bit >= 0; bit--) {
            /* r <<= 1 */
            uint32_t carry = (a->s[bit / 32] >> (bit % 32)) & 1U;
            for (int i = 0; i < 8; i++) {
                uint32_t next = r.s[i] >> 31;
                r.s[i] = (r.s[i] << 1) | carry;
                carry = next;
            }
            /* compare r >= b */
            int ge = 1;
            for (int i = 7; i >= 0; i--) {
                if (r.s[i] != b->s[i]) { ge = r.s[i] > b->s[i]; break; }
            }
            if (ge) {
                uint64_t borrow = 0;
                for (int i = 0; i < 8; i++) {
                    uint64_t sub = (uint64_t)b->s[i] + borrow;
                    if (r.s[i] >= sub) { r.s[i] = (uint32_t)(r.s[i] - sub); borrow = 0; }
                    else { r.s[i] = (uint32_t)((1ULL << 32) + r.s[i] - sub); borrow = 1; }
                }
                q.s[bit / 32] |= (1U << (bit % 32));
            }
        }
    }
    if (quotient) *quotient = q;
    if (remainder) *remainder = r;
}
