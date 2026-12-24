#include "omw_compat.h"
#include <stdlib.h>
#include <string.h>

#define MAX_KEYS 32
#define MAX_OBS 16

typedef struct { char key[64]; char value[128]; } kv;
typedef struct { omw_observe_fn fn; void *ctx; } observer;

struct omw_observable {
    kv items[MAX_KEYS];
    int n;
    observer obs[MAX_OBS];
    int nobs;
};

omw_observable *omw_observable_create(void) { return calloc(1, sizeof(omw_observable)); }

void omw_observable_destroy(omw_observable *obj) { free(obj); }

int omw_observable_set(omw_observable *obj, const char *key, const char *value) {
    if (!obj || !key) return -1;
    for (int i = 0; i < obj->n; i++) {
        if (strcmp(obj->items[i].key, key) == 0) {
            strncpy(obj->items[i].value, value ? value : "", 127);
            for (int j = 0; j < obj->nobs; j++) if (obj->obs[j].fn) obj->obs[j].fn(obj->obs[j].ctx, key);
            return 0;
        }
    }
    if (obj->n >= MAX_KEYS) return -1;
    strncpy(obj->items[obj->n].key, key, 63);
    strncpy(obj->items[obj->n].value, value ? value : "", 127);
    obj->n++;
    for (int j = 0; j < obj->nobs; j++) if (obj->obs[j].fn) obj->obs[j].fn(obj->obs[j].ctx, key);
    return 0;
}

const char *omw_observable_get(const omw_observable *obj, const char *key) {
    if (!obj || !key) return NULL;
    for (int i = 0; i < obj->n; i++) if (strcmp(obj->items[i].key, key) == 0) return obj->items[i].value;
    return NULL;
}

int omw_observable_subscribe(omw_observable *obj, omw_observe_fn fn, void *ctx) {
    if (!obj || !fn || obj->nobs >= MAX_OBS) return -1;
    obj->obs[obj->nobs].fn = fn;
    obj->obs[obj->nobs].ctx = ctx;
    obj->nobs++;
    return 0;
}

void omw_observable_unsubscribe_all(omw_observable *obj) {
    if (obj) obj->nobs = 0;
}
