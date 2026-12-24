#include "omw_compat.h"
#include <stdlib.h>
#include <string.h>

#define MAX_SCN 32

struct omw_scn_node {
    char name[64];
    omw_float x, y, z;
    omw_scn_node *children[MAX_SCN];
    int n;
};

omw_scn_node *omw_scn_node_create(const char *name) {
    omw_scn_node *n = calloc(1, sizeof(*n));
    if (n && name) strncpy(n->name, name, 63);
    return n;
}

void omw_scn_node_destroy(omw_scn_node *node) {
    if (!node) return;
    for (int i = 0; i < node->n; i++) omw_scn_node_destroy(node->children[i]);
    free(node);
}

void omw_scn_node_add_child(omw_scn_node *parent, omw_scn_node *child) {
    if (!parent || !child || parent->n >= MAX_SCN) return;
    parent->children[parent->n++] = child;
}

void omw_scn_node_set_position(omw_scn_node *node, omw_float x, omw_float y, omw_float z) {
    if (!node) return;
    node->x = x; node->y = y; node->z = z;
}

void omw_scn_node_position(const omw_scn_node *node, omw_float *x, omw_float *y, omw_float *z) {
    if (!node) return;
    if (x) *x = node->x;
    if (y) *y = node->y;
    if (z) *z = node->z;
}

size_t omw_scn_node_child_count(const omw_scn_node *node) { return node ? (size_t)node->n : 0; }
omw_scn_node *omw_scn_child_at(const omw_scn_node *node, size_t i) {
    if (!node || i >= (size_t)node->n) return NULL;
    return node->children[i];
}

omw_scn_node *omw_scn_child_named(omw_scn_node *node, const char *name) {
    if (!node || !name) return NULL;
    if (strcmp(node->name, name) == 0) return node;
    for (int i = 0; i < node->n; i++) {
        omw_scn_node *f = omw_scn_child_named(node->children[i], name);
        if (f) return f;
    }
    return NULL;
}

const char *omw_scn_node_name(const omw_scn_node *node) { return node ? node->name : ""; }
