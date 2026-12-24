#include "omw_compat.h"
#include <stdlib.h>
#include <string.h>

#define MAX_AX 32

struct omw_ax {
    char role[32];
    char label[64];
    omw_rect frame;
    omw_ax *children[MAX_AX];
    int n;
};

omw_ax *omw_ax_create(const char *role, const char *label) {
    omw_ax *el = calloc(1, sizeof(*el));
    if (!el) return NULL;
    if (role) strncpy(el->role, role, 31);
    if (label) strncpy(el->label, label, 63);
    return el;
}

void omw_ax_destroy(omw_ax *el) {
    if (!el) return;
    for (int i = 0; i < el->n; i++) omw_ax_destroy(el->children[i]);
    free(el);
}

void omw_ax_add_child(omw_ax *parent, omw_ax *child) {
    if (!parent || !child || parent->n >= MAX_AX) return;
    parent->children[parent->n++] = child;
}

void omw_ax_set_frame(omw_ax *el, omw_rect frame) { if (el) el->frame = frame; }
omw_rect omw_ax_frame(const omw_ax *el) { return el ? el->frame : omw_rect_make(0, 0, 0, 0); }
const char *omw_ax_role(const omw_ax *el) { return el ? el->role : ""; }
const char *omw_ax_label(const omw_ax *el) { return el ? el->label : ""; }
size_t omw_ax_child_count(const omw_ax *el) { return el ? (size_t)el->n : 0; }
omw_ax *omw_ax_child_at(const omw_ax *el, size_t i) {
    if (!el || i >= (size_t)el->n) return NULL;
    return el->children[i];
}

omw_ax *omw_ax_hit_test(omw_ax *root, omw_point p) {
    if (!root) return NULL;
    for (int i = root->n - 1; i >= 0; i--) {
        omw_ax *hit = omw_ax_hit_test(root->children[i], p);
        if (hit) return hit;
    }
    if (omw_rect_contains_point(root->frame, p)) return root;
    return NULL;
}
