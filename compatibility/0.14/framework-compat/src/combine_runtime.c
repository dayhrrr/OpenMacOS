#include "omw_compat.h"
#include <stdlib.h>

typedef enum { PUB_JUST, PUB_PASS, PUB_MAP } pub_kind;

struct omw_publisher {
    pub_kind kind;
    int64_t just;
    omw_publisher *src;
    int64_t (*mapfn)(int64_t, void *);
    void *mapctx;
    omw_subscription *subs[32];
    int nsubs;
    int completed;
    int refs;
};

struct omw_subscription {
    omw_publisher *pub;
    omw_receive_fn recv;
    omw_complete_fn done;
    void *ctx;
    int cancelled;
};

static void retain_pub(omw_publisher *p) { if (p) p->refs++; }

omw_publisher *omw_just_i64(int64_t value) {
    omw_publisher *p = calloc(1, sizeof(*p));
    if (!p) return NULL;
    p->kind = PUB_JUST;
    p->just = value;
    p->refs = 1;
    return p;
}

omw_publisher *omw_passthrough_i64(void) {
    omw_publisher *p = calloc(1, sizeof(*p));
    if (!p) return NULL;
    p->kind = PUB_PASS;
    p->refs = 1;
    return p;
}

omw_publisher *omw_map_i64(omw_publisher *src, int64_t (*fn)(int64_t, void *), void *ctx) {
    if (!src || !fn) return NULL;
    omw_publisher *p = calloc(1, sizeof(*p));
    if (!p) return NULL;
    p->kind = PUB_MAP;
    p->src = src;
    retain_pub(src);
    p->mapfn = fn;
    p->mapctx = ctx;
    p->refs = 1;
    return p;
}

static void deliver(omw_publisher *pub, int64_t value) {
    if (!pub) return;
    if (pub->kind == PUB_MAP) {
        deliver(pub, pub->mapfn(value, pub->mapctx));
        return;
    }
    for (int i = 0; i < pub->nsubs; i++) {
        omw_subscription *s = pub->subs[i];
        if (s && !s->cancelled && s->recv) s->recv(s->ctx, &value);
    }
}

static void finish(omw_publisher *pub, int failed) {
    if (!pub || pub->completed) return;
    pub->completed = 1;
    for (int i = 0; i < pub->nsubs; i++) {
        omw_subscription *s = pub->subs[i];
        if (s && !s->cancelled && s->done) s->done(s->ctx, failed);
    }
}

/* Map publishers re-bind delivery through the mapped publisher itself. */
static void deliver_mapped(omw_publisher *map, int64_t value) {
    int64_t mapped = map->mapfn(value, map->mapctx);
    for (int i = 0; i < map->nsubs; i++) {
        omw_subscription *s = map->subs[i];
        if (s && !s->cancelled && s->recv) s->recv(s->ctx, &mapped);
    }
}

static void on_src_value(void *ctx, const void *value) {
    omw_publisher *map = ctx;
    deliver_mapped(map, *(const int64_t *)value);
}

static void on_src_done(void *ctx, int failed) {
    finish((omw_publisher *)ctx, failed);
}

omw_subscription *omw_sink_i64(omw_publisher *pub, omw_receive_fn recv, omw_complete_fn done, void *ctx) {
    if (!pub || pub->nsubs >= 32) return NULL;
    omw_subscription *s = calloc(1, sizeof(*s));
    if (!s) return NULL;
    s->pub = pub;
    s->recv = recv;
    s->done = done;
    s->ctx = ctx;
    pub->subs[pub->nsubs++] = s;
    retain_pub(pub);
    if (pub->kind == PUB_JUST) {
        int64_t v = pub->just;
        if (recv) recv(ctx, &v);
        if (done) done(ctx, 0);
        pub->completed = 1;
    } else if (pub->kind == PUB_MAP && pub->src) {
        omw_sink_i64(pub->src, on_src_value, on_src_done, pub);
    }
    return s;
}

void omw_passthrough_send(omw_publisher *pub, int64_t value) {
    if (!pub || pub->kind != PUB_PASS || pub->completed) return;
    deliver(pub, value);
}

void omw_passthrough_complete(omw_publisher *pub) {
    if (!pub || pub->kind != PUB_PASS) return;
    finish(pub, 0);
}

void omw_subscription_cancel(omw_subscription *sub) {
    if (sub) sub->cancelled = 1;
}

void omw_publisher_release(omw_publisher *pub) {
    if (!pub) return;
    if (--pub->refs > 0) return;
    if (pub->src) omw_publisher_release(pub->src);
    for (int i = 0; i < pub->nsubs; i++) free(pub->subs[i]);
    free(pub);
}
