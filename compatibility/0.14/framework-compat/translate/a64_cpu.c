#include "omw_a64.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#define CPU_TYPE_ARM64 0x0100000Cu
#define MEM_SIZE (16u * 1024u * 1024u)
#define STACK_TOP 0x0000000160000000ULL

extern int omw_macho_foreach_segment(const uint8_t *data, size_t len,
    void (*fn)(const char *name, uint64_t vmaddr, uint64_t vmsize,
               uint64_t fileoff, uint64_t filesize, void *ctx),
    void *ctx);

struct omw_a64_cpu {
    uint64_t x[32]; /* x31 is SP when used as SP; ZR handled at decode */
    uint64_t pc;
    uint32_t nzcv;
    uint8_t *mem;
    uint8_t q[32][16];
    uint64_t mem_base;
    int exited;
    int exit_code;
    char out[4096];
    size_t out_len;
    uint8_t *image_rw;
    size_t image_len;
};

static uint32_t bits(uint32_t v, int hi, int lo) {
    return (v >> lo) & ((1u << (hi - lo + 1)) - 1u);
}

static int64_t sign_extend(uint64_t v, int width) {
    uint64_t m = 1ULL << (width - 1);
    return (int64_t)((v ^ m) - m);
}

static uint64_t rd_reg(omw_a64_cpu *c, int r, int sp) {
    if (r == 31) return sp ? c->x[31] : 0;
    return c->x[r];
}
static void wr_reg(omw_a64_cpu *c, int r, uint64_t v, int sp, int sf) {
    if (!sf) v &= 0xFFFFFFFFu;
    if (r == 31) {
        if (sp) c->x[31] = v;
        return;
    }
    c->x[r] = v;
}

static int mem_ok(omw_a64_cpu *c, uint64_t addr, size_t n) {
    return addr >= c->mem_base && addr + n <= c->mem_base + MEM_SIZE;
}

static uint64_t mem_read(omw_a64_cpu *c, uint64_t addr, int bytes) {
    if (!mem_ok(c, addr, (size_t)bytes)) return 0;
    uint64_t v = 0;
    memcpy(&v, c->mem + (addr - c->mem_base), (size_t)bytes);
    return v;
}
static void mem_write(omw_a64_cpu *c, uint64_t addr, uint64_t v, int bytes) {
    if (!mem_ok(c, addr, (size_t)bytes)) return;
    memcpy(c->mem + (addr - c->mem_base), &v, (size_t)bytes);
}

static void set_nzcv_add(omw_a64_cpu *c, uint64_t a, uint64_t b, uint64_t r, int sf, int sub) {
    if (!sf) { a &= 0xFFFFFFFFu; b &= 0xFFFFFFFFu; r &= 0xFFFFFFFFu; }
    c->nzcv = 0;
    if (sf ? (int64_t)r < 0 : (int32_t)r < 0) c->nzcv |= 8;
    if (r == 0) c->nzcv |= 4;
    if (sub) {
        if (a >= b) c->nzcv |= 2; /* C = no borrow */
        int sa = sf ? ((int64_t)a < 0) : ((int32_t)a < 0);
        int sb = sf ? ((int64_t)b < 0) : ((int32_t)b < 0);
        int sr = sf ? ((int64_t)r < 0) : ((int32_t)r < 0);
        if (sa != sb && sa != sr) c->nzcv |= 1;
    } else {
        if (r < a) c->nzcv |= 2;
        int sa = sf ? ((int64_t)a < 0) : ((int32_t)a < 0);
        int sb = sf ? ((int64_t)b < 0) : ((int32_t)b < 0);
        int sr = sf ? ((int64_t)r < 0) : ((int32_t)r < 0);
        if (sa == sb && sa != sr) c->nzcv |= 1;
    }
}

static void set_nz(omw_a64_cpu *c, uint64_t v, int sf) {
    set_nzcv_add(c, v, 0, v, sf, 0);
}

static int cond_holds(uint32_t nzcv, int cond) {
    int n = (nzcv >> 3) & 1, z = (nzcv >> 2) & 1, C = (nzcv >> 1) & 1, v = nzcv & 1;
    switch (cond) {
    case 0: return z;
    case 1: return !z;
    case 2: return C;
    case 3: return !C;
    case 4: return n;
    case 5: return !n;
    case 6: return v;
    case 7: return !v;
    case 8: return C && !z;
    case 9: return !C || z;
    case 10: return n == v;
    case 11: return n != v;
    case 12: return !z && n == v;
    case 13: return z || n != v;
    default: return 1;
    }
}

typedef struct {
    omw_a64_cpu *cpu;
    const uint8_t *data;
} map_ctx;

static void map_seg(const char *name, uint64_t vmaddr, uint64_t vmsize,
                    uint64_t fileoff, uint64_t filesize, void *ctx) {
    map_ctx *m = ctx;
    if (!strcmp(name, "__PAGEZERO") || vmsize == 0) return;
    if (m->cpu->mem_base == 0) m->cpu->mem_base = vmaddr & ~0xFFFULL;
    if (fileoff + filesize > m->cpu->image_len) return;
    if (vmaddr < m->cpu->mem_base) return;
    uint64_t off = vmaddr - m->cpu->mem_base;
    if (off + filesize > MEM_SIZE) return;
    memcpy(m->cpu->mem + off, m->data + fileoff, (size_t)filesize);
}

omw_a64_cpu *omw_a64_load(const uint8_t *data, size_t len) {
    const uint8_t *slice = NULL;
    size_t slen = 0;
    if (omw_macho_extract_slice(data, len, CPU_TYPE_ARM64, &slice, &slen) != 0) return NULL;
    omw_macho_kind kind;
    if (omw_macho_classify(slice, slen, &kind) != 0) return NULL;
    omw_a64_cpu *c = calloc(1, sizeof(*c));
    if (!c) return NULL;
    c->mem = calloc(1, MEM_SIZE);
    if (!c->mem) { free(c); return NULL; }
    c->image_rw = malloc(slen);
    if (!c->image_rw) { free(c->mem); free(c); return NULL; }
    memcpy(c->image_rw, slice, slen);
    c->image_len = slen;
    map_ctx mc = {c, c->image_rw};
    omw_macho_foreach_segment(c->image_rw, slen, map_seg, &mc);
    omw_a64_bind_libsystem(c);
    mc.data = c->image_rw;
    omw_macho_foreach_segment(c->image_rw, slen, map_seg, &mc);
    /* LC_MAIN entryoff is a file offset; TEXT typically starts at 0. */
    uint64_t text_vm = c->mem_base ? c->mem_base : 0x100000000ULL;
    c->pc = text_vm + kind.entry;
    c->x[31] = c->mem_base + MEM_SIZE - 0x100;
    c->x[30] = 0; /* LR: return from main stops */
    (void)STACK_TOP;
    return c;
}

void omw_a64_destroy(omw_a64_cpu *cpu) {
    if (!cpu) return;
    free(cpu->mem);
    free(cpu->image_rw);
    free(cpu);
}

uint64_t omw_a64_reg(const omw_a64_cpu *cpu, int idx) {
    if (!cpu || idx < 0 || idx > 31) return 0;
    return cpu->x[idx];
}
uint64_t omw_a64_pc(const omw_a64_cpu *cpu) { return cpu ? cpu->pc : 0; }
int omw_a64_exit_code(const omw_a64_cpu *cpu) { return cpu ? cpu->exit_code : -1; }
const char *omw_a64_stdout(const omw_a64_cpu *cpu) { return cpu ? cpu->out : ""; }

static int handle_svc(omw_a64_cpu *c) {
    uint64_t nr = c->x[16];
    if (nr == 1) { /* exit */
        c->exited = 1;
        c->exit_code = (int)c->x[0];
        return 1;
    }
    if (nr == 3) { /* read: stdin only */
        c->x[0] = 0;
        return 0;
    }
    if (nr == 5 || nr == 6) { /* open/close: report failure honestly */
        c->x[0] = (uint64_t)-1;
        return 0;
    }
    if (nr == 4) { /* write */
        int fd = (int)c->x[0];
        uint64_t buf = c->x[1];
        uint64_t n = c->x[2];
        if (n > 1024) n = 1024;
        if (mem_ok(c, buf, (size_t)n)) {
            if (fd == 1 || fd == 2) {
                size_t room = sizeof(c->out) - 1 - c->out_len;
                size_t cp = n < room ? (size_t)n : room;
                memcpy(c->out + c->out_len, c->mem + (buf - c->mem_base), cp);
                c->out_len += cp;
                c->out[c->out_len] = 0;
                if (fd == 1) fwrite(c->mem + (buf - c->mem_base), 1, (size_t)n, stdout);
            }
            c->x[0] = n;
        } else {
            c->x[0] = (uint64_t)-1;
        }
        return 0;
    }
    c->x[0] = (uint64_t)-1;
    return 0;
}

static int step(omw_a64_cpu *c) {
    if (c->exited) return 1;
    if (c->pc == 0) { /* returned from main */
        c->exited = 1;
        c->exit_code = (int)c->x[0];
        return 1;
    }
    uint32_t insn = (uint32_t)mem_read(c, c->pc, 4);
    uint64_t pc = c->pc;
    c->pc += 4;

    /* NOP */
    if (insn == 0xD503201F) return 0;

    /* SVC */
    if ((insn & 0xFFE0001F) == 0xD4000001) {
        return handle_svc(c);
    }

    /* RET / BR / BLR */
    if ((insn & 0xFFFFFC1F) == 0xD65F0000) { /* RET */
        int rn = (int)bits(insn, 9, 5);
        c->pc = rd_reg(c, rn, 0);
        return 0;
    }
    if ((insn & 0xFFFFFC1F) == 0xD61F0000) { /* BR */
        c->pc = rd_reg(c, (int)bits(insn, 9, 5), 0);
        return 0;
    }
    if ((insn & 0xFFFFFC1F) == 0xD63F0000) { /* BLR */
        c->x[30] = c->pc;
        c->pc = rd_reg(c, (int)bits(insn, 9, 5), 0);
        return 0;
    }

    /* B / BL */
    if ((insn & 0x7C000000) == 0x14000000) {
        int64_t imm = sign_extend(bits(insn, 25, 0), 26) << 2;
        if (insn & 0x80000000) c->x[30] = c->pc;
        c->pc = pc + (uint64_t)imm;
        return 0;
    }

    /* B.cond */
    if ((insn & 0xFF000010) == 0x54000000) {
        int64_t imm = sign_extend(bits(insn, 23, 5), 19) << 2;
        int cond = (int)bits(insn, 3, 0);
        if (cond_holds(c->nzcv, cond)) c->pc = pc + (uint64_t)imm;
        return 0;
    }

    /* CBZ / CBNZ */
    if ((insn & 0x7E000000) == 0x34000000) {
        int sf = (int)bits(insn, 31, 31);
        int rt = (int)bits(insn, 4, 0);
        int64_t imm = sign_extend(bits(insn, 23, 5), 19) << 2;
        uint64_t v = rd_reg(c, rt, 0);
        if (!sf) v &= 0xFFFFFFFFu;
        int is_cbnz = (int)bits(insn, 24, 24);
        if ((v == 0) ^ is_cbnz) c->pc = pc + (uint64_t)imm;
        return 0;
    }

    /* ADR / ADRP */
    if ((insn & 0x1F000000) == 0x10000000) {
        int rd = (int)bits(insn, 4, 0);
        uint64_t immlo = bits(insn, 30, 29);
        uint64_t immhi = bits(insn, 23, 5);
        int64_t imm = sign_extend((immhi << 2) | immlo, 21);
        int page = (int)bits(insn, 31, 31);
        uint64_t base = page ? (pc & ~0xFFFULL) : pc;
        wr_reg(c, rd, base + (page ? (uint64_t)(imm << 12) : (uint64_t)imm), 0, 1);
        return 0;
    }

    /* MOVZ / MOVN / MOVK */
    if ((insn & 0x1F800000) == 0x12800000) {
        int sf = (int)bits(insn, 31, 31);
        int opc = (int)bits(insn, 30, 29);
        int hw = (int)bits(insn, 22, 21);
        uint64_t imm = bits(insn, 20, 5);
        int rd = (int)bits(insn, 4, 0);
        uint64_t val = imm << (hw * 16);
        if (opc == 0) val = ~val; /* MOVN */
        if (opc == 3) { /* MOVK */
            uint64_t cur = rd_reg(c, rd, 0);
            uint64_t mask = 0xFFFFULL << (hw * 16);
            val = (cur & ~mask) | val;
        }
        wr_reg(c, rd, val, 0, sf);
        return 0;
    }

    /* ADD/SUB immediate */
    if ((insn & 0x1F000000) == 0x11000000) {
        int sf = (int)bits(insn, 31, 31);
        int op = (int)bits(insn, 30, 30);
        int S = (int)bits(insn, 29, 29);
        int sh = (int)bits(insn, 22, 22);
        uint64_t imm = bits(insn, 21, 10);
        if (sh) imm <<= 12;
        int rn = (int)bits(insn, 9, 5);
        int rd = (int)bits(insn, 4, 0);
        uint64_t a = rd_reg(c, rn, 1);
        uint64_t r = op ? a - imm : a + imm;
        if (S) set_nzcv_add(c, a, imm, r, sf, op);
        wr_reg(c, rd, r, !S, sf);
        return 0;
    }

    /* ADD/SUB shifted register */
    if ((insn & 0x1F200000) == 0x0B000000) {
        int sf = (int)bits(insn, 31, 31);
        int op = (int)bits(insn, 30, 30);
        int S = (int)bits(insn, 29, 29);
        int rm = (int)bits(insn, 20, 16);
        int rn = (int)bits(insn, 9, 5);
        int rd = (int)bits(insn, 4, 0);
        int shift = (int)bits(insn, 23, 22);
        int amount = (int)bits(insn, 15, 10);
        uint64_t a = rd_reg(c, rn, 0);
        uint64_t b = rd_reg(c, rm, 0);
        if (!sf) { a &= 0xFFFFFFFFu; b &= 0xFFFFFFFFu; }
        if (shift == 0) b <<= amount;
        else if (shift == 1) b >>= amount;
        else if (shift == 2) b = (uint64_t)((sf ? (int64_t)b : (int32_t)b) >> amount);
        if (!sf) b &= 0xFFFFFFFFu;
        uint64_t r = op ? a - b : a + b;
        if (S) set_nzcv_add(c, a, b, r, sf, op);
        wr_reg(c, rd, r, 0, sf);
        return 0;
    }

    /* MADD / MSUB */
    if ((insn & 0x1F000000) == 0x1B000000) {
        int sf = (int)bits(insn, 31, 31);
        int rm = (int)bits(insn, 20, 16);
        int ra = (int)bits(insn, 14, 10);
        int rn = (int)bits(insn, 9, 5);
        int rd = (int)bits(insn, 4, 0);
        int sub = (int)bits(insn, 15, 15);
        uint64_t r = rd_reg(c, ra, 0) + (sub ? -1 : 1) * rd_reg(c, rn, 0) * rd_reg(c, rm, 0);
        wr_reg(c, rd, r, 0, sf);
        return 0;
    }

    /* Logical shifted register: AND/ORR/EOR ANDS */
    if ((insn & 0x1F000000) == 0x0A000000) {
        int sf = (int)bits(insn, 31, 31);
        int opc = (int)bits(insn, 30, 29);
        int rm = (int)bits(insn, 20, 16);
        int rn = (int)bits(insn, 9, 5);
        int rd = (int)bits(insn, 4, 0);
        uint64_t a = rd_reg(c, rn, 0), b = rd_reg(c, rm, 0), r = 0;
        if (opc == 0 || opc == 3) r = a & b;
        else if (opc == 1) r = a | b;
        else r = a ^ b;
        if (opc == 3) set_nz(c, r, sf);
        wr_reg(c, rd, r, 0, sf);
        return 0;
    }

    /* LDR/STR unsigned immediate */
    if ((insn & 0x3B000000) == 0x39000000 && (insn & 0x04000000) == 0) {
        int size = (int)bits(insn, 31, 30);
        int opc = (int)bits(insn, 23, 22);
        uint64_t imm = bits(insn, 21, 10);
        int rn = (int)bits(insn, 9, 5);
        int rt = (int)bits(insn, 4, 0);
        int bytes = 1 << size;
        uint64_t addr = rd_reg(c, rn, 1) + (imm << size);
        if (opc == 0) mem_write(c, addr, rd_reg(c, rt, 0), bytes);
        else wr_reg(c, rt, mem_read(c, addr, bytes), 0, size == 3);
        return 0;
    }

    /* LDP/STP signed offset */
    if ((insn & 0x3A000000) == 0x28000000) {
        int sf = (insn & 0x80000000) ? 1 : 0;
        int load = (int)bits(insn, 22, 22);
        int rt = (int)bits(insn, 4, 0);
        int rn = (int)bits(insn, 9, 5);
        int rt2 = (int)bits(insn, 14, 10);
        int64_t imm = sign_extend(bits(insn, 21, 15), 7) * (sf ? 8 : 4);
        uint64_t addr = rd_reg(c, rn, 1) + (uint64_t)imm;
        int bytes = sf ? 8 : 4;
        if (load) {
            wr_reg(c, rt, mem_read(c, addr, bytes), 0, sf);
            wr_reg(c, rt2, mem_read(c, addr + (uint64_t)bytes, bytes), 0, sf);
        } else {
            mem_write(c, addr, rd_reg(c, rt, 0), bytes);
            mem_write(c, addr + (uint64_t)bytes, rd_reg(c, rt2, 0), bytes);
        }
        return 0;
    }

    /* LDUR / STUR unscaled immediate */
    if ((insn & 0x3B200C00) == 0x38000000) {
        int size = (int)bits(insn, 31, 30);
        int opc = (int)bits(insn, 23, 22);
        int64_t imm = sign_extend(bits(insn, 20, 12), 9);
        int rn = (int)bits(insn, 9, 5);
        int rt = (int)bits(insn, 4, 0);
        int bytes = 1 << size;
        uint64_t addr = rd_reg(c, rn, 1) + (uint64_t)imm;
        if (opc == 0) mem_write(c, addr, rd_reg(c, rt, 0), bytes);
        else wr_reg(c, rt, mem_read(c, addr, bytes), 0, size == 3 || opc == 2);
        return 0;
    }

    /* LDRSW unsigned immediate */
    if ((insn & 0xFFC00000) == 0xB9800000) {
        uint64_t imm = bits(insn, 21, 10);
        int rn = (int)bits(insn, 9, 5);
        int rt = (int)bits(insn, 4, 0);
        uint64_t addr = rd_reg(c, rn, 1) + (imm << 2);
        int32_t v = (int32_t)mem_read(c, addr, 4);
        wr_reg(c, rt, (uint64_t)(int64_t)v, 0, 1);
        return 0;
    }

    /* LDR/STR register offset */
    if ((insn & 0x3B200C00) == 0x38200800) {
        int size = (int)bits(insn, 31, 30);
        int opc = (int)bits(insn, 23, 22);
        int rm = (int)bits(insn, 20, 16);
        int option = (int)bits(insn, 15, 13);
        int S = (int)bits(insn, 12, 12);
        int rn = (int)bits(insn, 9, 5);
        int rt = (int)bits(insn, 4, 0);
        uint64_t idx = rd_reg(c, rm, 0);
        if (option == 2 || option == 6) idx &= 0xFFFFFFFFu; /* W-form */
        if (option == 6) idx = (uint64_t)(int64_t)(int32_t)idx;
        if (S) idx <<= size;
        uint64_t addr = rd_reg(c, rn, 1) + idx;
        int bytes = 1 << size;
        if (opc == 0) mem_write(c, addr, rd_reg(c, rt, 0), bytes);
        else wr_reg(c, rt, mem_read(c, addr, bytes), 0, size == 3);
        return 0;
    }

    /* SIMD/FP 128-bit LDR/STR unsigned immediate */
    if ((insn & 0xFFC00000) == 0x3DC00000 || (insn & 0xFFC00000) == 0x3D800000) {
        int load = (insn & 0x00400000) != 0;
        uint64_t imm = bits(insn, 21, 10);
        int rn = (int)bits(insn, 9, 5);
        int rt = (int)bits(insn, 4, 0);
        uint64_t addr = rd_reg(c, rn, 1) + (imm << 4);
        if (!mem_ok(c, addr, 16)) return 0;
        if (load) memcpy(c->q[rt], c->mem + (addr - c->mem_base), 16);
        else memcpy(c->mem + (addr - c->mem_base), c->q[rt], 16);
        return 0;
    }

    /* Unimplemented: stop with diagnostic in x0 */
    fprintf(stderr, "omw-a64: unimplemented insn 0x%08x at 0x%llx\n", insn, (unsigned long long)pc);
    c->exited = 1;
    c->exit_code = 127;
    return 1;
}

static uint64_t libsystem_resolve(const char *name, void *ctx) {
    omw_a64_cpu *c = ctx;
    uint64_t base = c->mem_base + 0x800000;
    if (!name) return 0;
    if (!strcmp(name, "___stack_chk_guard") || !strcmp(name, "__stack_chk_guard"))
        return base;
    if (!strcmp(name, "___stack_chk_fail") || !strcmp(name, "__stack_chk_fail"))
        return base + 16;
    if (!strcmp(name, "_malloc")) return base + 32;
    if (!strcmp(name, "_memcpy")) return base + 48;
    return 0;
}

int omw_a64_bind_libsystem(omw_a64_cpu *cpu) {
    if (!cpu || !cpu->image_rw) return -1;
    uint64_t base = cpu->mem_base + 0x800000;
    /* Install a tiny libSystem island in the mapped window. */
    uint64_t guard = 0xC0DEC0DE5A5A5A5AULL;
    if (base + 64 < cpu->mem_base + MEM_SIZE) {
        memcpy(cpu->mem + (base - cpu->mem_base), &guard, 8);
        uint32_t loop = 0x14000000; /* b . */
        memcpy(cpu->mem + (base + 16 - cpu->mem_base), &loop, 4);
    }
    return omw_dyld_apply_chained(cpu->image_rw, cpu->image_len, 0, libsystem_resolve, cpu);
}

int omw_a64_run(omw_a64_cpu *cpu, uint64_t max_steps) {
    if (!cpu) return -1;
    for (uint64_t i = 0; i < max_steps && !cpu->exited; i++) {
        if (step(cpu)) break;
    }
    return cpu->exited ? cpu->exit_code : -2;
}
