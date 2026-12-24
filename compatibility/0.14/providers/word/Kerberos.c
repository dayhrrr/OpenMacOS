#include <stdint.h>
int32_t krb5_init_context(void **ctx) { if (ctx) *ctx = 0; return -1; }
void krb5_free_context(void *ctx) { (void)ctx; }
