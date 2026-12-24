#include <CoreGraphics/CoreGraphics.h>
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    void *data;
    unsigned long height;
    unsigned long width;
    size_t rowBytes;
} omw_vImage_Buffer;

typedef struct {
    uint32_t bitsPerComponent;
    uint32_t bitsPerPixel;
    CGColorSpaceRef colorSpace;
    CGBitmapInfo bitmapInfo;
    uint32_t version;
    const CGFloat *decode;
    CGColorRenderingIntent renderingIntent;
} omw_vImage_CGImageFormat;

typedef long omw_vImage_Error;
typedef uint32_t omw_vImage_Flags;

enum {
    OMW_kvImageNoError = 0,
    OMW_kvImageNullPointerArgument = -21772,
    OMW_kvImageMemoryAllocationError = -21768,
    OMW_kvImageGetTempBufferSize = 128
};

omw_vImage_Error vImagePremultiplyData_RGBA8888(const omw_vImage_Buffer *src,
                                                const omw_vImage_Buffer *dest,
                                                omw_vImage_Flags flags)
{
    (void)flags;
    if (!src || !dest || !src->data || !dest->data) return OMW_kvImageNullPointerArgument;
    unsigned long h = src->height < dest->height ? src->height : dest->height;
    unsigned long w = src->width < dest->width ? src->width : dest->width;
    for (unsigned long y = 0; y < h; ++y) {
        const uint8_t *s = (const uint8_t *)src->data + y * src->rowBytes;
        uint8_t *d = (uint8_t *)dest->data + y * dest->rowBytes;
        for (unsigned long x = 0; x < w; ++x) {
            uint32_t a = s[3];
            d[0] = (uint8_t)((s[0] * a + 127) / 255);
            d[1] = (uint8_t)((s[1] * a + 127) / 255);
            d[2] = (uint8_t)((s[2] * a + 127) / 255);
            d[3] = (uint8_t)a;
            s += 4;
            d += 4;
        }
    }
    return OMW_kvImageNoError;
}

omw_vImage_Error vImageUnpremultiplyData_RGBA8888(const omw_vImage_Buffer *src,
                                                  const omw_vImage_Buffer *dest,
                                                  omw_vImage_Flags flags)
{
    (void)flags;
    if (!src || !dest || !src->data || !dest->data) return OMW_kvImageNullPointerArgument;
    unsigned long h = src->height < dest->height ? src->height : dest->height;
    unsigned long w = src->width < dest->width ? src->width : dest->width;
    for (unsigned long y = 0; y < h; ++y) {
        const uint8_t *s = (const uint8_t *)src->data + y * src->rowBytes;
        uint8_t *d = (uint8_t *)dest->data + y * dest->rowBytes;
        for (unsigned long x = 0; x < w; ++x) {
            uint32_t a = s[3];
            if (a == 0) {
                d[0] = d[1] = d[2] = d[3] = 0;
            } else if (a == 255) {
                d[0] = s[0]; d[1] = s[1]; d[2] = s[2]; d[3] = 255;
            } else {
                uint32_t r = (s[0] * 255 + a / 2) / a;
                uint32_t g = (s[1] * 255 + a / 2) / a;
                uint32_t b = (s[2] * 255 + a / 2) / a;
                d[0] = r > 255 ? 255 : (uint8_t)r;
                d[1] = g > 255 ? 255 : (uint8_t)g;
                d[2] = b > 255 ? 255 : (uint8_t)b;
                d[3] = (uint8_t)a;
            }
            s += 4;
            d += 4;
        }
    }
    return OMW_kvImageNoError;
}

omw_vImage_Error vImageVerticalReflect_ARGB8888(const omw_vImage_Buffer *src,
                                                const omw_vImage_Buffer *dest,
                                                omw_vImage_Flags flags)
{
    (void)flags;
    if (!src || !dest || !src->data || !dest->data) return OMW_kvImageNullPointerArgument;
    unsigned long h = src->height < dest->height ? src->height : dest->height;
    unsigned long w = src->width < dest->width ? src->width : dest->width;
    size_t rowCopy = w * 4;
    if (src->data == dest->data) {
        uint8_t *tmp = (uint8_t *)malloc(rowCopy);
        if (!tmp) return OMW_kvImageMemoryAllocationError;
        for (unsigned long y = 0; y < h / 2; ++y) {
            uint8_t *top = (uint8_t *)dest->data + y * dest->rowBytes;
            uint8_t *bot = (uint8_t *)dest->data + (h - 1 - y) * dest->rowBytes;
            memcpy(tmp, top, rowCopy);
            memcpy(top, bot, rowCopy);
            memcpy(bot, tmp, rowCopy);
        }
        free(tmp);
    } else {
        for (unsigned long y = 0; y < h; ++y) {
            const uint8_t *s = (const uint8_t *)src->data + (h - 1 - y) * src->rowBytes;
            uint8_t *d = (uint8_t *)dest->data + y * dest->rowBytes;
            memcpy(d, s, rowCopy);
        }
    }
    return OMW_kvImageNoError;
}

omw_vImage_Error vImageHistogramCalculation_ARGB8888(const omw_vImage_Buffer *src,
                                                     unsigned long *histogram[4],
                                                     omw_vImage_Flags flags)
{
    (void)flags;
    if (!src || !src->data || !histogram) return OMW_kvImageNullPointerArgument;
    for (int c = 0; c < 4; ++c) {
        if (histogram[c]) memset(histogram[c], 0, 256 * sizeof(unsigned long));
    }
    for (unsigned long y = 0; y < src->height; ++y) {
        const uint8_t *row = (const uint8_t *)src->data + y * src->rowBytes;
        for (unsigned long x = 0; x < src->width; ++x) {
            for (int c = 0; c < 4; ++c) {
                if (histogram[c]) histogram[c][row[x * 4 + c]]++;
            }
        }
    }
    return OMW_kvImageNoError;
}

omw_vImage_Error vImageBoxConvolve_ARGB8888(const omw_vImage_Buffer *src,
                                            const omw_vImage_Buffer *dest,
                                            void *tempBuffer,
                                            unsigned long srcOffsetToROI_X,
                                            unsigned long srcOffsetToROI_Y,
                                            uint32_t kernel_height,
                                            uint32_t kernel_width,
                                            const uint8_t backgroundColor[4],
                                            omw_vImage_Flags flags)
{
    (void)tempBuffer;
    (void)backgroundColor;
    if (flags & OMW_kvImageGetTempBufferSize) return 0;
    if (!src || !dest || !src->data || !dest->data) return OMW_kvImageNullPointerArgument;
    long rh = (long)(kernel_height / 2);
    long rw = (long)(kernel_width / 2);
    long sh = (long)src->height;
    long sw = (long)src->width;
    for (unsigned long y = 0; y < dest->height; ++y) {
        uint8_t *drow = (uint8_t *)dest->data + y * dest->rowBytes;
        long cy = (long)(y + srcOffsetToROI_Y);
        for (unsigned long x = 0; x < dest->width; ++x) {
            long cx = (long)(x + srcOffsetToROI_X);
            uint32_t acc[4] = {0, 0, 0, 0};
            uint32_t cnt = 0;
            for (long ky = -rh; ky <= rh; ++ky) {
                long sy = cy + ky;
                if (sy < 0) sy = 0;
                if (sy >= sh) sy = sh - 1;
                const uint8_t *srow = (const uint8_t *)src->data + (unsigned long)sy * src->rowBytes;
                for (long kx = -rw; kx <= rw; ++kx) {
                    long sx = cx + kx;
                    if (sx < 0) sx = 0;
                    if (sx >= sw) sx = sw - 1;
                    const uint8_t *p = srow + (unsigned long)sx * 4;
                    acc[0] += p[0]; acc[1] += p[1]; acc[2] += p[2]; acc[3] += p[3];
                    cnt++;
                }
            }
            if (cnt == 0) cnt = 1;
            drow[x * 4 + 0] = (uint8_t)(acc[0] / cnt);
            drow[x * 4 + 1] = (uint8_t)(acc[1] / cnt);
            drow[x * 4 + 2] = (uint8_t)(acc[2] / cnt);
            drow[x * 4 + 3] = (uint8_t)(acc[3] / cnt);
        }
    }
    return OMW_kvImageNoError;
}

omw_vImage_Error vImageDilate_ARGBFFFF(const omw_vImage_Buffer *src,
                                       const omw_vImage_Buffer *dest,
                                       unsigned long srcOffsetToROI_X,
                                       unsigned long srcOffsetToROI_Y,
                                       const float *kernel,
                                       unsigned long kernel_height,
                                       unsigned long kernel_width,
                                       omw_vImage_Flags flags)
{
    if (flags & OMW_kvImageGetTempBufferSize) return 0;
    if (!src || !dest || !src->data || !dest->data) return OMW_kvImageNullPointerArgument;
    long rh = (long)(kernel_height / 2);
    long rw = (long)(kernel_width / 2);
    long sh = (long)src->height;
    long sw = (long)src->width;
    for (unsigned long y = 0; y < dest->height; ++y) {
        float *drow = (float *)((uint8_t *)dest->data + y * dest->rowBytes);
        long cy = (long)(y + srcOffsetToROI_Y);
        for (unsigned long x = 0; x < dest->width; ++x) {
            long cx = (long)(x + srcOffsetToROI_X);
            float best[4] = {-INFINITY, -INFINITY, -INFINITY, -INFINITY};
            for (long ky = -rh; ky <= rh; ++ky) {
                long sy = cy + ky;
                if (sy < 0) sy = 0;
                if (sy >= sh) sy = sh - 1;
                const float *srow = (const float *)((const uint8_t *)src->data + (unsigned long)sy * src->rowBytes);
                for (long kx = -rw; kx <= rw; ++kx) {
                    long sx = cx + kx;
                    if (sx < 0) sx = 0;
                    if (sx >= sw) sx = sw - 1;
                    float kv = kernel ? kernel[(unsigned long)(ky + rh) * kernel_width + (unsigned long)(kx + rw)] : 0.0f;
                    const float *p = srow + (unsigned long)sx * 4;
                    for (int c = 0; c < 4; ++c) {
                        float v = p[c] + kv;
                        if (v > best[c]) best[c] = v;
                    }
                }
            }
            for (int c = 0; c < 4; ++c) drow[x * 4 + c] = best[c];
        }
    }
    return OMW_kvImageNoError;
}

omw_vImage_Error vImageScale_ARGB8888(const omw_vImage_Buffer *src,
                                      const omw_vImage_Buffer *dest,
                                      void *tempBuffer,
                                      omw_vImage_Flags flags)
{
    (void)tempBuffer;
    if (flags & OMW_kvImageGetTempBufferSize) return 0;
    if (!src || !dest || !src->data || !dest->data) return OMW_kvImageNullPointerArgument;
    if (dest->width == 0 || dest->height == 0 || src->width == 0 || src->height == 0) return OMW_kvImageNoError;
    for (unsigned long y = 0; y < dest->height; ++y) {
        unsigned long sy = (y * src->height) / dest->height;
        if (sy >= src->height) sy = src->height - 1;
        const uint8_t *srow = (const uint8_t *)src->data + sy * src->rowBytes;
        uint8_t *drow = (uint8_t *)dest->data + y * dest->rowBytes;
        for (unsigned long x = 0; x < dest->width; ++x) {
            unsigned long sx = (x * src->width) / dest->width;
            if (sx >= src->width) sx = src->width - 1;
            memcpy(drow + x * 4, srow + sx * 4, 4);
        }
    }
    return OMW_kvImageNoError;
}

omw_vImage_Error vImageBuffer_InitWithCGImage(omw_vImage_Buffer *buf,
                                              omw_vImage_CGImageFormat *format,
                                              const CGFloat *backgroundColor,
                                              CGImageRef image,
                                              omw_vImage_Flags flags)
{
    (void)backgroundColor;
    if (!buf || !image) return OMW_kvImageNullPointerArgument;
    size_t w = CGImageGetWidth(image);
    size_t h = CGImageGetHeight(image);
    size_t bpp = (format && format->bitsPerPixel) ? format->bitsPerPixel : 32;
    size_t bpc = (format && format->bitsPerComponent) ? format->bitsPerComponent : 8;
    size_t rowBytes = ((w * (bpp / 8)) + 15) & ~(size_t)15;
    void *data = (flags & 512) ? buf->data : calloc(h ? h : 1, rowBytes ? rowBytes : 16);
    if (!data) return OMW_kvImageMemoryAllocationError;
    CGColorSpaceRef cs = (format && format->colorSpace) ? format->colorSpace : CGColorSpaceCreateDeviceRGB();
    CGBitmapInfo bi = format ? format->bitmapInfo : (CGBitmapInfo)kCGImageAlphaPremultipliedLast;
    CGContextRef ctx = CGBitmapContextCreate(data, w, h, bpc, rowBytes, cs, bi);
    if (ctx) {
        CGContextDrawImage(ctx, CGRectMake(0, 0, (CGFloat)w, (CGFloat)h), image);
        CGContextRelease(ctx);
    }
    if (!(format && format->colorSpace) && cs) CGColorSpaceRelease(cs);
    buf->data = data;
    buf->width = w;
    buf->height = h;
    buf->rowBytes = rowBytes;
    return OMW_kvImageNoError;
}

/* Big-integer Accelerate vU128 / vU256 (little-endian 32-bit limbs on x86_64) */
typedef struct { uint32_t s[4]; } omw_vU128;
typedef struct { uint32_t s[8]; } omw_vU256;

void vU128FullMultiply(const omw_vU128 *a, const omw_vU128 *b, omw_vU256 *r)
{
    uint64_t out[8] = {0};
    for (int i = 0; i < 4; ++i) {
        uint64_t carry = 0;
        for (int j = 0; j < 4; ++j) {
            uint64_t cur = out[i + j] + (uint64_t)a->s[i] * (uint64_t)b->s[j] + carry;
            out[i + j] = cur & 0xffffffffULL;
            carry = cur >> 32;
        }
        out[i + 4] += carry;
    }
    for (int i = 0; i < 8; ++i) r->s[i] = (uint32_t)out[i];
}

void vU256Add(const omw_vU256 *a, const omw_vU256 *b, omw_vU256 *r)
{
    uint64_t carry = 0;
    for (int i = 0; i < 8; ++i) {
        uint64_t sum = (uint64_t)a->s[i] + (uint64_t)b->s[i] + carry;
        r->s[i] = (uint32_t)sum;
        carry = sum >> 32;
    }
}

static int u256_cmp(const omw_vU256 *a, const omw_vU256 *b)
{
    for (int i = 7; i >= 0; --i) {
        if (a->s[i] < b->s[i]) return -1;
        if (a->s[i] > b->s[i]) return 1;
    }
    return 0;
}

static void u256_sub(omw_vU256 *a, const omw_vU256 *b)
{
    uint64_t borrow = 0;
    for (int i = 0; i < 8; ++i) {
        uint64_t av = a->s[i];
        uint64_t bv = (uint64_t)b->s[i] + borrow;
        if (av < bv) {
            a->s[i] = (uint32_t)((av + (1ULL << 32)) - bv);
            borrow = 1;
        } else {
            a->s[i] = (uint32_t)(av - bv);
            borrow = 0;
        }
    }
}

void vU256Divide(const omw_vU256 *a, const omw_vU256 *b, omw_vU256 *q, omw_vU256 *rem)
{
    omw_vU256 quotient = {{0}};
    omw_vU256 remainder = {{0}};
    int b_zero = 1;
    for (int i = 0; i < 8; ++i) if (b->s[i]) { b_zero = 0; break; }
    if (!b_zero) {
        for (int bit = 255; bit >= 0; --bit) {
            uint32_t carry = (a->s[bit / 32] >> (bit % 32)) & 1u;
            for (int i = 0; i < 8; ++i) {
                uint32_t next = remainder.s[i] >> 31;
                remainder.s[i] = (remainder.s[i] << 1) | carry;
                carry = next;
            }
            if (u256_cmp(&remainder, b) >= 0) {
                u256_sub(&remainder, b);
                quotient.s[bit / 32] |= (1u << (bit % 32));
            }
        }
    }
    if (q) *q = quotient;
    if (rem) *rem = remainder;
}

/* BLAS SGEMM (ILP64 NEWLAPACK ABI) */
void omw_cblas_sgemm_ilp64(int order, int transA, int transB,
                           int64_t M, int64_t N, int64_t K,
                           float alpha, const float *A, int64_t lda,
                           const float *B, int64_t ldb,
                           float beta, float *C, int64_t ldc)
    __asm__("_cblas_sgemm$NEWLAPACK$ILP64");

void omw_cblas_sgemm_ilp64(int order, int transA, int transB,
                           int64_t M, int64_t N, int64_t K,
                           float alpha, const float *A, int64_t lda,
                           const float *B, int64_t ldb,
                           float beta, float *C, int64_t ldc)
{
    int rowMajor = (order == 101);
    int tA = (transA != 111);
    int tB = (transB != 111);
    for (int64_t i = 0; i < M; ++i) {
        for (int64_t j = 0; j < N; ++j) {
            float sum = 0.0f;
            for (int64_t k = 0; k < K; ++k) {
                float av = rowMajor ? (tA ? A[k * lda + i] : A[i * lda + k])
                                    : (tA ? A[i * lda + k] : A[k * lda + i]);
                float bv = rowMajor ? (tB ? B[j * ldb + k] : B[k * ldb + j])
                                    : (tB ? B[k * ldb + j] : B[j * ldb + k]);
                sum += av * bv;
            }
            float *dst = rowMajor ? &C[i * ldc + j] : &C[j * ldc + i];
            *dst = alpha * sum + (beta == 0.0f ? 0.0f : beta * (*dst));
        }
    }
}
