#include "omw_a64.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int fail = 0;
#define CHECK(c, m) do { if (c) {} else { fail++; fprintf(stderr, "FAIL translate: %s\n", m); } } while (0)

static uint8_t *read_file(const char *path, size_t *len) {
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    fseek(f, 0, SEEK_END);
    long n = ftell(f);
    fseek(f, 0, SEEK_SET);
    uint8_t *b = malloc((size_t)n);
    if (b && fread(b, 1, (size_t)n, f) != (size_t)n) { free(b); fclose(f); return NULL; }
    fclose(f);
    *len = (size_t)n;
    return b;
}

int main(int argc, char **argv) {
    const char *ret42 = argc > 1 ? argv[1] : "/tmp/a64/ret42";
    const char *hello = argc > 2 ? argv[2] : "/tmp/a64/hello";
    size_t n = 0;
    uint8_t *img = read_file(ret42, &n);
    CHECK(img != NULL, "read ret42");
    if (img) {
        omw_macho_kind k;
        CHECK(omw_macho_classify(img, n, &k) == 0 && k.has_arm64_slice, "classify arm64");
        omw_a64_cpu *cpu = omw_a64_load(img, n);
        CHECK(cpu != NULL, "load ret42");
        if (cpu) {
            int rc = omw_a64_run(cpu, 1000);
            CHECK(rc == 42, "arm64 main returns 42");
            omw_a64_destroy(cpu);
        }
        free(img);
    }
    img = read_file(hello, &n);
    CHECK(img != NULL, "read hello");
    if (img) {
        omw_a64_cpu *cpu = omw_a64_load(img, n);
        CHECK(cpu != NULL, "load hello");
        if (cpu) {
            int rc = omw_a64_run_translated(cpu, 1000);
            CHECK(rc == 0, "hello exit 0");
            CHECK(strstr(omw_a64_stdout(cpu), "hello arm64") != NULL, "hello stdout");
            omw_a64_destroy(cpu);
        }
        free(img);
    }
    uint8_t x86[32];
    int tn = omw_a64_translate_insn(0xD2800540, 0, x86, sizeof(x86));
    CHECK(tn > 0, "translate movz");
    const char *sum = argc > 3 ? argv[3] : "build/a64/sum";
    img = read_file(sum, &n);
    if (img) {
        omw_a64_cpu *cpu = omw_a64_load(img, n);
        CHECK(cpu != NULL, "load sum");
        if (cpu) {
            int rc = omw_a64_run(cpu, 10000);
            CHECK(rc == 55, "arm64 loop sums 1..10");
            omw_a64_destroy(cpu);
        }
        char binds[2048];
        int undef = omw_dyld_list_undefined(img, n, binds, sizeof(binds));
        CHECK(undef >= 0, "dyld inspect sum");
        free(img);
    }
    if (fail) { fprintf(stderr, "%d translate checks failed\n", fail); return 1; }
    printf("translate tests ok\n");
    return 0;
}
