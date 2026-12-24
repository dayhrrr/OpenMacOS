#include <errno.h>
#include <sched.h>
#include <stddef.h>
#include <stdint.h>
#include <sys/time.h>
#include <sys/types.h>
#include <sys/uio.h>
#include <unistd.h>
#include <wchar.h>

/* 1. Floating-point environment (x86_64 Darwin fenv_t = 16 bytes) */
typedef struct {
    unsigned short __control;
    unsigned short __status;
    unsigned int __mxcsr;
    char __reserved[8];
} omw_fenv_t;

const omw_fenv_t _FE_DFL_ENV = { 0x037f, 0x0000, 0x1f80, {0} };

int fegetexceptflag(unsigned short *flagp, int excepts)
{
    if (!flagp) return -1;
    unsigned short sw = 0;
    unsigned int mxcsr = 0;
    __asm__ __volatile__("fnstsw %0" : "=m"(sw));
    __asm__ __volatile__("stmxcsr %0" : "=m"(mxcsr));
    *flagp = (unsigned short)((sw | (mxcsr & 0x3f)) & (unsigned short)excepts);
    return 0;
}

int fesetround(int round)
{
    if ((round & ~0x0c00) != 0) return -1;
    unsigned short cw = 0;
    unsigned int mxcsr = 0;
    __asm__ __volatile__("fnstcw %0" : "=m"(cw));
    cw = (unsigned short)((cw & ~0x0c00) | (unsigned short)round);
    __asm__ __volatile__("fldcw %0" : : "m"(cw));
    __asm__ __volatile__("stmxcsr %0" : "=m"(mxcsr));
    mxcsr = (mxcsr & ~0x6000u) | ((unsigned int)round << 3);
    __asm__ __volatile__("ldmxcsr %0" : : "m"(mxcsr));
    return 0;
}

/* 2. Fork malloc hooks (safe no-ops) */
void _malloc_fork_prepare(void) {}
void _malloc_fork_parent(void) {}

/* 3. Backtrace image offsets */
int backtrace_image_offsets(void *const *array, void *image_offsets, int size)
{
    (void)array;
    (void)image_offsets;
    (void)size;
    return 0;
}

/* 4. Block-based binary search */
void *bsearch_b(const void *key, const void *base, size_t nel, size_t width,
                int (^compar)(const void *, const void *))
{
    if (!base || !compar || width == 0) return NULL;
    size_t lo = 0, hi = nel;
    while (lo < hi) {
        size_t mid = lo + (hi - lo) / 2;
        const char *elem = (const char *)base + mid * width;
        int cmp = compar(key, elem);
        if (cmp == 0) return (void *)elem;
        if (cmp < 0) hi = mid;
        else lo = mid + 1;
    }
    return NULL;
}

/* 5. Legacy ftime(3) */
struct omw_timeb {
    time_t time;
    unsigned short millitm;
    short timezone;
    short dstflag;
};

int ftime(struct omw_timeb *tp)
{
    if (!tp) {
        errno = EFAULT;
        return -1;
    }
    struct timeval tv;
    struct timezone tz;
    if (gettimeofday(&tv, &tz) != 0) return -1;
    tp->time = tv.tv_sec;
    tp->millitm = (unsigned short)(tv.tv_usec / 1000);
    tp->timezone = (short)tz.tz_minuteswest;
    tp->dstflag = (short)tz.tz_dsttime;
    return 0;
}

/* 6. Wide-char ASCII predicate */
int iswascii(wint_t wc)
{
    return (wc >= 0 && wc <= 0x7f) ? 1 : 0;
}

/* 7. POSIX positional scatter/gather I/O */
ssize_t preadv(int fd, const struct iovec *iov, int iovcnt, off_t offset)
{
    if (!iov || iovcnt < 0) {
        errno = EINVAL;
        return -1;
    }
    ssize_t total = 0;
    for (int i = 0; i < iovcnt; ++i) {
        if (iov[i].iov_len == 0) continue;
        ssize_t n = pread(fd, iov[i].iov_base, iov[i].iov_len, offset + total);
        if (n < 0) return total > 0 ? total : -1;
        total += n;
        if ((size_t)n < iov[i].iov_len) break;
    }
    return total;
}

ssize_t pwritev(int fd, const struct iovec *iov, int iovcnt, off_t offset)
{
    if (!iov || iovcnt < 0) {
        errno = EINVAL;
        return -1;
    }
    ssize_t total = 0;
    for (int i = 0; i < iovcnt; ++i) {
        if (iov[i].iov_len == 0) continue;
        ssize_t n = pwrite(fd, iov[i].iov_base, iov[i].iov_len, offset + total);
        if (n < 0) return total > 0 ? total : -1;
        total += n;
        if ((size_t)n < iov[i].iov_len) break;
    }
    return total;
}

/* 8. Threading & icache */
void pthread_yield_np(void)
{
    (void)sched_yield();
}

void sys_icache_invalidate(void *start, size_t len)
{
    (void)start;
    (void)len;
    /* x86_64 has hardware-coherent instruction cache. */
    __asm__ __volatile__("" ::: "memory");
}

/* 9. Error count & VM page mask */
const int sys_nerr = 107;
const uintptr_t vm_page_mask = 4095;

/* 10. Mach VM / IPC wrappers */
extern int mach_msg(void *msg, int option, uint32_t send_size, uint32_t rcv_size,
                    uint32_t rcv_name, uint32_t timeout, uint32_t notify);

int mach_msg_overwrite(void *msg, int option, uint32_t send_size, uint32_t rcv_size,
                       uint32_t rcv_name, uint32_t timeout, uint32_t notify,
                       void *rcv_msg, uint32_t rcv_limit)
{
    (void)rcv_msg;
    (void)rcv_limit;
    return mach_msg(msg, option, send_size, rcv_size, rcv_name, timeout, notify);
}

int mach_vm_page_query(uint32_t target_map, uint64_t offset, int *disposition, int *ref_count)
{
    (void)target_map;
    (void)offset;
    if (disposition) *disposition = 0;
    if (ref_count) *ref_count = 0;
    return 5; /* KERN_FAILURE */
}

int vm_read(uint32_t target_task, uintptr_t address, uintptr_t size,
            uintptr_t *data, uint32_t *dataCnt)
{
    (void)target_task;
    (void)address;
    (void)size;
    if (data) *data = 0;
    if (dataCnt) *dataCnt = 0;
    return 5; /* KERN_FAILURE */
}
