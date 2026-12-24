#include "omw_a64.h"
#include <stdio.h>
#include <stdlib.h>

static uint8_t *read_file(const char *path, size_t *len) {
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    fseek(f, 0, SEEK_END);
    long n = ftell(f);
    fseek(f, 0, SEEK_SET);
    if (n <= 0) { fclose(f); return NULL; }
    uint8_t *b = malloc((size_t)n);
    if (!b) { fclose(f); return NULL; }
    if (fread(b, 1, (size_t)n, f) != (size_t)n) { free(b); fclose(f); return NULL; }
    fclose(f);
    *len = (size_t)n;
    return b;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "usage: omw-run <mach-o>\n");
        return 2;
    }
    size_t len = 0;
    uint8_t *data = read_file(argv[1], &len);
    if (!data) { perror(argv[1]); return 2; }
    omw_macho_kind kind;
    if (omw_macho_classify(data, len, &kind) != 0) {
        fprintf(stderr, "not a recognized Mach-O\n");
        free(data);
        return 2;
    }
    printf("fat=%d x86_64=%d arm64=%d entry=0x%llx\n",
           kind.is_fat, kind.has_x86_64_slice, kind.has_arm64_slice,
           (unsigned long long)kind.entry);
    if (kind.has_x86_64_slice && !kind.has_arm64_slice) {
        printf("native x86_64 slice present; no translation needed\n");
        free(data);
        return 0;
    }
    if (!kind.has_arm64_slice) {
        fprintf(stderr, "no ARM64 slice to translate\n");
        free(data);
        return 2;
    }
    omw_a64_cpu *cpu = omw_a64_load(data, len);
    free(data);
    if (!cpu) { fprintf(stderr, "failed to load ARM64 Mach-O\n"); return 2; }
    uint8_t x86[32];
    int tn = omw_a64_translate_insn(0xD2800540, 0, x86, sizeof(x86)); /* mov x0,#42 */
    printf("translated mov x0,#42 -> %d x86 bytes\n", tn);
    int rc = omw_a64_run_translated(cpu, 100000);
    printf("exit=%d x0=%llu stdout=%s\n", rc,
           (unsigned long long)omw_a64_reg(cpu, 0), omw_a64_stdout(cpu));
    omw_a64_destroy(cpu);
    return rc == 0 || rc == 42 ? 0 : rc;
}
