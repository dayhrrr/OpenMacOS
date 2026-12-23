/* Minimal libOMW_System provider for PureDarwin 2026.12.
 * PureDarwin 2026.12 libSystem.B.dylib already exports vm_page_mask, mach_msg_overwrite,
 * vm_read, mach_vm_page_query, preadv, pwritev, ftime, bsearch_b, fegetexceptflag,
 * fesetround, _FE_DFL_ENV, _malloc_fork_prepare/parent, iswascii, pthread_yield_np,
 * sys_icache_invalidate, and sys_nerr. Shadowing them caused Chrome SIGSEGV (exit 139).
 * Only backtrace_image_offsets is missing from PureDarwin 2026.12.
 */
#include <stddef.h>

int backtrace_image_offsets(void *const *array, void *image_offsets, int size)
{
    (void)array;
    (void)image_offsets;
    (void)size;
    return 0;
}
