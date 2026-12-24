#include <stdint.h>
typedef uint32_t GLenum;
typedef int32_t GLsizei;

/* Apple-specific texture memory hint; safe no-op on Mesa/llvmpipe. */
void glTextureRangeAPPLE(GLenum target, GLsizei length, const void *pointer) {
    (void)target;
    (void)length;
    (void)pointer;
}
