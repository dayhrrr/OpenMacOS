#include "omw_compat.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MAX_CAL 16
#define MAX_EVT 256

struct omw_event_store {
    omw_calendar cals[MAX_CAL];
    int ncals;
    omw_event evts[MAX_EVT];
    int nevts;
    int next_id;
};

omw_event_store *omw_event_store_create(void) {
    omw_event_store *s = calloc(1, sizeof(*s));
    if (!s) return NULL;
    s->ncals = 1;
    strcpy(s->cals[0].identifier, "local-calendar");
    strcpy(s->cals[0].title, "OpenMac Calendar");
    s->next_id = 1;
    return s;
}

void omw_event_store_destroy(omw_event_store *store) { free(store); }

int omw_event_store_calendar_count(const omw_event_store *store) {
    return store ? store->ncals : 0;
}

int omw_event_store_get_calendar(const omw_event_store *store, int index, omw_calendar *out) {
    if (!store || !out || index < 0 || index >= store->ncals) return -1;
    *out = store->cals[index];
    return 0;
}

int omw_event_store_save(omw_event_store *store, omw_event *event) {
    if (!store || !event) return -1;
    if (event->end < event->start) return -1;
    if (event->identifier[0]) {
        for (int i = 0; i < store->nevts; i++) {
            if (strcmp(store->evts[i].identifier, event->identifier) == 0) {
                store->evts[i] = *event;
                return 0;
            }
        }
    } else {
        snprintf(event->identifier, sizeof(event->identifier), "evt-%d", store->next_id++);
    }
    if (!event->calendar_id[0]) strcpy(event->calendar_id, store->cals[0].identifier);
    if (store->nevts >= MAX_EVT) return -1;
    store->evts[store->nevts++] = *event;
    return 0;
}

int omw_event_store_remove(omw_event_store *store, const char *identifier) {
    if (!store || !identifier) return -1;
    for (int i = 0; i < store->nevts; i++) {
        if (strcmp(store->evts[i].identifier, identifier) == 0) {
            memmove(&store->evts[i], &store->evts[i + 1], (size_t)(store->nevts - i - 1) * sizeof(omw_event));
            store->nevts--;
            return 0;
        }
    }
    return -1;
}

int omw_event_store_fetch(const omw_event_store *store, double start, double end,
                          omw_event *out, int cap) {
    if (!store || !out || cap <= 0) return 0;
    int n = 0;
    for (int i = 0; i < store->nevts && n < cap; i++) {
        if (store->evts[i].end >= start && store->evts[i].start <= end) {
            out[n++] = store->evts[i];
        }
    }
    return n;
}

int omw_event_store_event_count(const omw_event_store *store) {
    return store ? store->nevts : 0;
}
