/* Minimal clean-room ARM64 libSystem for translated Darwin binaries.
 * Freestanding: no host libc headers.
 */
typedef unsigned long size_t;

unsigned long __stack_chk_guard = 0xC0DEC0DE5A5A5A5AUL;

void __stack_chk_fail(void) {
    for (;;) {}
}

void *memcpy(void *dst, const void *src, size_t n) {
    unsigned char *d = dst;
    const unsigned char *s = src;
    while (n--) *d++ = *s++;
    return dst;
}

void *memset(void *dst, int c, size_t n) {
    unsigned char *d = dst;
    while (n--) *d++ = (unsigned char)c;
    return dst;
}

static unsigned char heap[1 << 20];
static size_t heap_off;

void *malloc(size_t n) {
    n = (n + 15u) & ~15u;
    if (heap_off + n > sizeof(heap)) return 0;
    void *p = heap + heap_off;
    heap_off += n;
    return p;
}

void free(void *p) { (void)p; }

long write(int fd, const void *buf, unsigned long n) {
    (void)fd; (void)buf;
    return (long)n;
}

void _exit(int code) { (void)code; for (;;) {} }
