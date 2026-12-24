#include "omw_compat.h"
#include <stdlib.h>
#include <string.h>

#define MAX_HIST 64

typedef struct { char url[256]; char title[128]; } hist_item;

struct omw_web_history {
    hist_item items[MAX_HIST];
    int n;
    int index; /* current, -1 if empty */
};

omw_web_history *omw_web_history_create(void) {
    omw_web_history *h = calloc(1, sizeof(*h));
    if (h) h->index = -1;
    return h;
}

void omw_web_history_destroy(omw_web_history *h) { free(h); }

int omw_web_history_load(omw_web_history *h, const char *url, const char *title) {
    if (!h || !url) return -1;
    if (h->index + 1 < h->n) h->n = h->index + 1; /* drop forward stack */
    if (h->n >= MAX_HIST) {
        memmove(&h->items[0], &h->items[1], (size_t)(MAX_HIST - 1) * sizeof(hist_item));
        h->n = MAX_HIST - 1;
        h->index = h->n - 1;
    }
    memset(&h->items[h->n], 0, sizeof(hist_item));
    strncpy(h->items[h->n].url, url, 255);
    if (title) strncpy(h->items[h->n].title, title, 127);
    h->index = h->n;
    h->n++;
    return 0;
}

int omw_web_history_go_back(omw_web_history *h) {
    if (!h || h->index <= 0) return -1;
    h->index--;
    return 0;
}

int omw_web_history_go_forward(omw_web_history *h) {
    if (!h || h->index < 0 || h->index + 1 >= h->n) return -1;
    h->index++;
    return 0;
}

bool omw_web_history_can_go_back(const omw_web_history *h) { return h && h->index > 0; }
bool omw_web_history_can_go_forward(const omw_web_history *h) { return h && h->index >= 0 && h->index + 1 < h->n; }
const char *omw_web_history_url(const omw_web_history *h) {
    return (h && h->index >= 0) ? h->items[h->index].url : "";
}
const char *omw_web_history_title(const omw_web_history *h) {
    return (h && h->index >= 0) ? h->items[h->index].title : "";
}
size_t omw_web_history_count(const omw_web_history *h) { return h ? (size_t)h->n : 0; }
