/* Clean-room AArch64 Mach-O loader, interpreter, and x86_64 translator.
 * Public ARM and Mach-O encodings only. No Apple translator code.
 */
#ifndef OMW_A64_H
#define OMW_A64_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct omw_a64_cpu omw_a64_cpu;

typedef struct {
    uint32_t cputype;
    uint32_t filetype;
    uint64_t entry;
    int is_arm64;
    int is_x86_64;
    int is_fat;
    int has_arm64_slice;
    int has_x86_64_slice;
} omw_macho_kind;

int omw_macho_classify(const uint8_t *data, size_t len, omw_macho_kind *out);
int omw_macho_extract_slice(const uint8_t *data, size_t len, uint32_t cputype,
                            const uint8_t **slice, size_t *slice_len);

omw_a64_cpu *omw_a64_load(const uint8_t *data, size_t len);
void omw_a64_destroy(omw_a64_cpu *cpu);
int omw_a64_run(omw_a64_cpu *cpu, uint64_t max_steps);
uint64_t omw_a64_reg(const omw_a64_cpu *cpu, int idx);
uint64_t omw_a64_pc(const omw_a64_cpu *cpu);
int omw_a64_exit_code(const omw_a64_cpu *cpu);
const char *omw_a64_stdout(const omw_a64_cpu *cpu);

/* Translate one AArch64 instruction to x86_64 bytes. Returns bytes written or -1. */
int omw_a64_translate_insn(uint32_t insn, uint64_t pc, uint8_t *out, size_t cap);

/* Run by translating basic blocks to x86_64 when the host is x86_64; otherwise interpret. */
int omw_a64_run_translated(omw_a64_cpu *cpu, uint64_t max_steps);

int omw_dyld_list_undefined(const uint8_t *data, size_t len, char *out, size_t cap);
int omw_dyld_apply_chained(uint8_t *image, size_t len, uint64_t slide,
                           uint64_t (*resolver)(const char *name, void *ctx), void *ctx);
int omw_a64_bind_libsystem(omw_a64_cpu *cpu);

#ifdef __cplusplus
}
#endif

#endif
