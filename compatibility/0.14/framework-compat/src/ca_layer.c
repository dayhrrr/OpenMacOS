#include "omw_compat.h"
#include <stdlib.h>
#include <string.h>

#define OMW_MAX_SUBLAYERS 64

struct omw_layer {
    omw_rect bounds;
    omw_point position;
    omw_point anchor;
    omw_affine transform;
    float opacity;
    bool hidden;
    char name[64];
    omw_layer *superlayer;
    omw_layer *sublayers[OMW_MAX_SUBLAYERS];
    size_t nsub;
};

omw_layer *omw_layer_create(void) {
    omw_layer *l = calloc(1, sizeof(*l));
    if (!l) return NULL;
    l->bounds = omw_rect_make(0, 0, 0, 0);
    l->position = omw_point_make(0, 0);
    l->anchor = omw_point_make(0.5, 0.5);
    l->transform = omw_affine_identity();
    l->opacity = 1.0f;
    return l;
}

void omw_layer_destroy(omw_layer *layer) {
    if (!layer) return;
    omw_layer_remove_from_superlayer(layer);
    for (size_t i = 0; i < layer->nsub; i++) {
        layer->sublayers[i]->superlayer = NULL;
        omw_layer_destroy(layer->sublayers[i]);
    }
    free(layer);
}

void omw_layer_set_bounds(omw_layer *layer, omw_rect bounds) { if (layer) layer->bounds = bounds; }
omw_rect omw_layer_bounds(const omw_layer *layer) { return layer ? layer->bounds : omw_rect_make(0, 0, 0, 0); }
void omw_layer_set_position(omw_layer *layer, omw_point position) { if (layer) layer->position = position; }
omw_point omw_layer_position(const omw_layer *layer) { return layer ? layer->position : omw_point_make(0, 0); }
void omw_layer_set_anchor(omw_layer *layer, omw_point anchor) { if (layer) layer->anchor = anchor; }
omw_point omw_layer_anchor(const omw_layer *layer) { return layer ? layer->anchor : omw_point_make(0.5, 0.5); }
void omw_layer_set_opacity(omw_layer *layer, float opacity) {
    if (!layer) return;
    if (opacity < 0) opacity = 0;
    if (opacity > 1) opacity = 1;
    layer->opacity = opacity;
}
float omw_layer_opacity(const omw_layer *layer) { return layer ? layer->opacity : 0; }
float omw_layer_presentation_opacity(const omw_layer *layer) {
    float o = 1.0f;
    for (const omw_layer *l = layer; l; l = l->superlayer) {
        if (l->hidden) return 0;
        o *= l->opacity;
    }
    return o;
}
void omw_layer_set_hidden(omw_layer *layer, bool hidden) { if (layer) layer->hidden = hidden; }
bool omw_layer_hidden(const omw_layer *layer) { return layer ? layer->hidden : true; }
void omw_layer_set_transform(omw_layer *layer, omw_affine t) { if (layer) layer->transform = t; }
omw_affine omw_layer_transform(const omw_layer *layer) { return layer ? layer->transform : omw_affine_identity(); }

omw_rect omw_layer_frame(const omw_layer *layer) {
    if (!layer) return omw_rect_make(0, 0, 0, 0);
    omw_float w = layer->bounds.size.width;
    omw_float h = layer->bounds.size.height;
    omw_float x = layer->position.x - layer->anchor.x * w;
    omw_float y = layer->position.y - layer->anchor.y * h;
    omw_rect local = omw_rect_make(x, y, w, h);
    return omw_rect_apply_affine(local, layer->transform);
}

void omw_layer_add_sublayer(omw_layer *parent, omw_layer *child) {
    if (!parent || !child || parent->nsub >= OMW_MAX_SUBLAYERS) return;
    omw_layer_remove_from_superlayer(child);
    parent->sublayers[parent->nsub++] = child;
    child->superlayer = parent;
}

void omw_layer_remove_from_superlayer(omw_layer *layer) {
    if (!layer || !layer->superlayer) return;
    omw_layer *p = layer->superlayer;
    size_t w = 0;
    for (size_t i = 0; i < p->nsub; i++) {
        if (p->sublayers[i] != layer) p->sublayers[w++] = p->sublayers[i];
    }
    p->nsub = w;
    layer->superlayer = NULL;
}

omw_layer *omw_layer_superlayer(const omw_layer *layer) { return layer ? layer->superlayer : NULL; }
size_t omw_layer_sublayer_count(const omw_layer *layer) { return layer ? layer->nsub : 0; }
omw_layer *omw_layer_sublayer_at(const omw_layer *layer, size_t index) {
    if (!layer || index >= layer->nsub) return NULL;
    return layer->sublayers[index];
}

static omw_point layer_to_super(const omw_layer *layer, omw_point p) {
    omw_rect f = omw_layer_frame(layer);
    omw_point local = omw_point_make(p.x + layer->bounds.origin.x, p.y + layer->bounds.origin.y);
    omw_point shifted = omw_point_make(local.x + (f.origin.x - layer->bounds.origin.x),
                                       local.y + (f.origin.y - layer->bounds.origin.y));
    return shifted;
}

omw_point omw_layer_convert_point_to(const omw_layer *layer, omw_point p, const omw_layer *target) {
    if (!layer) return p;
    omw_point cur = p;
    const omw_layer *l = layer;
    while (l && l != target) {
        cur = layer_to_super(l, cur);
        l = l->superlayer;
    }
    if (target && l != target) {
        /* target is not an ancestor: convert target to root then invert roughly via frames */
        omw_point t = omw_point_make(0, 0);
        const omw_layer *u = target;
        while (u) {
            t = layer_to_super(u, t);
            u = u->superlayer;
        }
        cur.x -= t.x;
        cur.y -= t.y;
    }
    return cur;
}

omw_layer *omw_layer_hit_test(omw_layer *layer, omw_point p) {
    if (!layer || layer->hidden || layer->opacity <= 0) return NULL;
    omw_rect f = omw_layer_frame(layer);
    if (!omw_rect_contains_point(f, p) && !omw_rect_contains_point(layer->bounds, p)) {
        /* also accept bounds-local points */
        if (!omw_rect_contains_point(omw_rect_make(0, 0, layer->bounds.size.width, layer->bounds.size.height), p) &&
            !omw_rect_contains_point(f, p)) {
            return NULL;
        }
    }
    for (size_t i = layer->nsub; i > 0; i--) {
        omw_layer *child = layer->sublayers[i - 1];
        omw_point cp = omw_point_make(p.x - omw_layer_frame(child).origin.x + child->bounds.origin.x,
                                      p.y - omw_layer_frame(child).origin.y + child->bounds.origin.y);
        omw_layer *hit = omw_layer_hit_test(child, omw_rect_contains_point(f, p) ? cp : p);
        if (hit) return hit;
        hit = omw_layer_hit_test(child, p);
        if (hit) return hit;
    }
    if (omw_rect_contains_point(f, p) ||
        omw_rect_contains_point(omw_rect_make(0, 0, layer->bounds.size.width, layer->bounds.size.height), p)) {
        return layer;
    }
    return NULL;
}

void omw_layer_set_name(omw_layer *layer, const char *name) {
    if (!layer) return;
    memset(layer->name, 0, sizeof(layer->name));
    if (name) strncpy(layer->name, name, sizeof(layer->name) - 1);
}
const char *omw_layer_name(const omw_layer *layer) { return layer ? layer->name : ""; }
