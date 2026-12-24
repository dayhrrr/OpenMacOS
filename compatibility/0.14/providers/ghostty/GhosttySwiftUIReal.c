#include <stdint.h>
#include <stddef.h>

extern void *swift_retain(void *obj);
extern void swift_release(void *obj);

static int32_t pd_kp_kind_writable(void) { return 1; }
static void *pd_kp_noop_assign(void *dest, void *src, void *meta) { (void)src; (void)meta; return dest; }
static void pd_kp_noop_void(void *obj, void *meta) { (void)obj; (void)meta; }
static uint32_t pd_kp_get_tag(void *obj, uint32_t emptyCases, void *meta) { (void)obj; (void)emptyCases; (void)meta; return 0; }

typedef struct {
    void *initBufWithCopyOfBuf;
    void *destroy;
    void *initWithCopy;
    void *assignWithCopy;
    void *initWithTake;
    void *assignWithTake;
    void *getEnumTagSinglePayload;
    void *storeEnumTagSinglePayload;
    size_t size;
    size_t stride;
    uint32_t flags;
    uint32_t extraInhabitantCount;
} SwiftVWT;

typedef struct {
    SwiftVWT *vwt;
    uint64_t kind;        // 0x200 (Struct)
    void *type_meta;      // ObservableObject T.self
    uint64_t pad0;
    uint64_t pad1;
} EnvValFullMeta;

typedef struct {
    SwiftVWT *vwt;
    uint64_t isa_words[18]; // +0x00..+0x8f
    void *kp_kind_fn;       // +0x90: vtable -> WritableKeyPath (1)
    void *root_meta;        // +0x98
    void *val_meta;         // +0xa0 -> &slot->val_meta.kind
    uint64_t pad[2];
} EnvKPIsa;

typedef struct {
    void *isa;              // -> &slot->kp_isa.isa_words[0]
    uint64_t refcount;      // 0xFFFFFFFFFFFFFFFF (immortal)
    uint64_t inline_offset; // 0xFFFFFFFFFFFFFFFF (~(-1) = 0)
    uint64_t pad[5];
} EnvKPObj;

typedef struct {
    void *type_meta;
    void *obj;
    EnvValFullMeta val_full_meta;
    EnvKPIsa kp_isa;
    EnvKPObj kp_obj;
} EnvSlot;

#define MAX_ENV_SLOTS 32
static EnvSlot g_env_slots[MAX_ENV_SLOTS];
static int g_env_slot_count = 0;

static EnvSlot *find_slot(void *type_meta) {
    for (int i = 0; i < g_env_slot_count; i++) {
        if (g_env_slots[i].type_meta == type_meta) return &g_env_slots[i];
    }
    return NULL;
}

static void *pd_env_kp_assign(void *dest, void *src, void *val_meta_ptr) {
    // val_meta_ptr points to &slot->val_full_meta.kind; type_meta is at +8
    void *type_meta = ((void **)val_meta_ptr)[1];
    void *new_obj = src ? *(void **)src : NULL;
    EnvSlot *slot = find_slot(type_meta);
    if (slot && new_obj) {
        swift_retain(new_obj);
        void *old_obj = slot->obj;
        slot->obj = new_obj;
        if (old_obj) swift_release(old_obj);
    }
    return dest;
}

static void *pd_env_kp_init_copy(void *dest, void *src, void *val_meta_ptr) {
    (void)src;
    void *type_meta = ((void **)val_meta_ptr)[1];
    EnvSlot *slot = find_slot(type_meta);
    void *cur = slot ? slot->obj : NULL;
    if (cur) swift_retain(cur);
    if (dest) *(void **)dest = cur;
    return dest;
}

static SwiftVWT g_env_vwt = {
    .initBufWithCopyOfBuf = (void *)pd_kp_noop_assign,
    .destroy = (void *)pd_kp_noop_void,
    .initWithCopy = (void *)pd_env_kp_init_copy,
    .assignWithCopy = (void *)pd_env_kp_assign,
    .initWithTake = (void *)pd_env_kp_init_copy,
    .assignWithTake = (void *)pd_env_kp_assign,
    .getEnumTagSinglePayload = (void *)pd_kp_get_tag,
    .storeEnumTagSinglePayload = (void *)pd_kp_noop_void,
    .size = 8,
    .stride = 8,
    .flags = 7,
    .extraInhabitantCount = 0,
};

void *pd_ghostty_env_store_kp(void *type_meta) {
    EnvSlot *slot = find_slot(type_meta);
    if (!slot) {
        if (g_env_slot_count >= MAX_ENV_SLOTS) {
            return &g_env_slots[0].kp_obj;
        }
        slot = &g_env_slots[g_env_slot_count++];
        slot->type_meta = type_meta;
        slot->obj = NULL;

        slot->val_full_meta.vwt = &g_env_vwt;
        slot->val_full_meta.kind = 0x200;
        slot->val_full_meta.type_meta = type_meta;

        slot->kp_isa.vwt = &g_env_vwt;
        slot->kp_isa.kp_kind_fn = (void *)pd_kp_kind_writable;
        slot->kp_isa.root_meta = NULL;
        slot->kp_isa.val_meta = (void *)&slot->val_full_meta.kind;

        slot->kp_obj.isa = (void *)&slot->kp_isa.isa_words[0];
        slot->kp_obj.refcount = 0xFFFFFFFFFFFFFFFFULL;
        slot->kp_obj.inline_offset = 0xFFFFFFFFFFFFFFFFULL;
    }
    return &slot->kp_obj;
}

typedef struct {
    void *store;
    int64_t seed;
} EnvObjRet;

// Swift ABI for _$s7SwiftUI17EnvironmentObjectVACyxGycfC:
// %rdi = ObjectType metadata, %rsi = ObservableObject witness table -> returns (%rax = _store, %rdx = _seed)
__asm__(".globl _$s7SwiftUI17EnvironmentObjectVACyxGycfC\n"
        "_$s7SwiftUI17EnvironmentObjectVACyxGycfC:\n"
        "  jmp _pd_ghostty_env_object_init\n");

EnvObjRet pd_ghostty_env_object_init(void *type_meta) {
    EnvSlot *slot = find_slot(type_meta);
    void *cur = slot ? slot->obj : NULL;
    if (cur) swift_retain(cur);
    EnvObjRet r = { cur, 0 };
    return r;
}

extern void swift_registerProtocolConformances(const void *begin, const void *end);
extern const char pd_swift5_proto_begin[];
extern const char pd_swift5_proto_end[];

__attribute__((constructor))
static void pd_ghostty_register_swift5_proto(void) {
    swift_registerProtocolConformances(pd_swift5_proto_begin, pd_swift5_proto_end);
}
