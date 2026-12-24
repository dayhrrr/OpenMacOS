#include "omw_compat.h"
#include <stdlib.h>
#include <string.h>

#define MAX_CHILDREN 32

struct omw_view {
    omw_view_kind kind;
    char text[128];
    omw_float font_size;
    omw_float spacing;
    omw_float pad;
    omw_float frame_w, frame_h;
    omw_view *children[MAX_CHILDREN];
    int nchild;
    omw_rect frame;
};

static omw_view *new_view(omw_view_kind k) {
    omw_view *v = calloc(1, sizeof(*v));
    if (v) v->kind = k;
    return v;
}

omw_view *omw_view_text(const char *text, omw_float font_size) {
    omw_view *v = new_view(OMW_VIEW_TEXT);
    if (!v) return NULL;
    if (text) strncpy(v->text, text, sizeof(v->text) - 1);
    v->font_size = font_size > 0 ? font_size : 13;
    return v;
}

omw_view *omw_view_stack(omw_view_kind kind, omw_float spacing) {
    if (kind != OMW_VIEW_VSTACK && kind != OMW_VIEW_HSTACK && kind != OMW_VIEW_ZSTACK) return NULL;
    omw_view *v = new_view(kind);
    if (v) v->spacing = spacing;
    return v;
}

omw_view *omw_view_spacer(void) { return new_view(OMW_VIEW_SPACER); }

omw_view *omw_view_padding(omw_view *child, omw_float pad) {
    omw_view *v = new_view(OMW_VIEW_PADDING);
    if (!v) return NULL;
    v->pad = pad;
    if (child) omw_view_add_child(v, child);
    return v;
}

omw_view *omw_view_frame(omw_view *child, omw_float w, omw_float h) {
    omw_view *v = new_view(OMW_VIEW_FRAME);
    if (!v) return NULL;
    v->frame_w = w;
    v->frame_h = h;
    if (child) omw_view_add_child(v, child);
    return v;
}

void omw_view_add_child(omw_view *parent, omw_view *child) {
    if (!parent || !child || parent->nchild >= MAX_CHILDREN) return;
    parent->children[parent->nchild++] = child;
}

omw_size omw_view_fitting_size(omw_view *root, omw_size proposed) {
    if (!root) return omw_size_make(0, 0);
    switch (root->kind) {
    case OMW_VIEW_TEXT: {
        omw_float w = omw_text_advance(root->text, root->font_size);
        return omw_size_make(w, root->font_size * 1.2);
    }
    case OMW_VIEW_SPACER:
        return omw_size_make(proposed.width, proposed.height);
    case OMW_VIEW_PADDING: {
        omw_size inner = omw_size_make(proposed.width - 2 * root->pad, proposed.height - 2 * root->pad);
        omw_size c = root->nchild ? omw_view_fitting_size(root->children[0], inner) : omw_size_make(0, 0);
        return omw_size_make(c.width + 2 * root->pad, c.height + 2 * root->pad);
    }
    case OMW_VIEW_FRAME: {
        omw_size c = root->nchild ? omw_view_fitting_size(root->children[0], proposed) : omw_size_make(0, 0);
        return omw_size_make(root->frame_w > 0 ? root->frame_w : c.width,
                             root->frame_h > 0 ? root->frame_h : c.height);
    }
    case OMW_VIEW_VSTACK: {
        omw_float w = 0, h = 0;
        for (int i = 0; i < root->nchild; i++) {
            omw_size c = omw_view_fitting_size(root->children[i], proposed);
            if (c.width > w) w = c.width;
            h += c.height;
            if (i) h += root->spacing;
        }
        return omw_size_make(w, h);
    }
    case OMW_VIEW_HSTACK: {
        omw_float w = 0, h = 0;
        for (int i = 0; i < root->nchild; i++) {
            omw_size c = omw_view_fitting_size(root->children[i], proposed);
            w += c.width;
            if (c.height > h) h = c.height;
            if (i) w += root->spacing;
        }
        return omw_size_make(w, h);
    }
    case OMW_VIEW_ZSTACK: {
        omw_float w = 0, h = 0;
        for (int i = 0; i < root->nchild; i++) {
            omw_size c = omw_view_fitting_size(root->children[i], proposed);
            if (c.width > w) w = c.width;
            if (c.height > h) h = c.height;
        }
        return omw_size_make(w, h);
    }
    }
    return omw_size_make(0, 0);
}

void omw_view_layout(omw_view *root, omw_rect bounds) {
    if (!root) return;
    root->frame = bounds;
    switch (root->kind) {
    case OMW_VIEW_PADDING: {
        if (root->nchild) {
            omw_rect inner = omw_rect_inset(bounds, root->pad, root->pad);
            omw_view_layout(root->children[0], inner);
        }
        break;
    }
    case OMW_VIEW_FRAME: {
        if (root->nchild) omw_view_layout(root->children[0], bounds);
        break;
    }
    case OMW_VIEW_VSTACK: {
        omw_float y = bounds.origin.y;
        for (int i = 0; i < root->nchild; i++) {
            omw_size c = omw_view_fitting_size(root->children[i], bounds.size);
            omw_rect r = omw_rect_make(bounds.origin.x, y, bounds.size.width, c.height);
            omw_view_layout(root->children[i], r);
            y += c.height + root->spacing;
        }
        break;
    }
    case OMW_VIEW_HSTACK: {
        omw_float x = bounds.origin.x;
        for (int i = 0; i < root->nchild; i++) {
            omw_size c = omw_view_fitting_size(root->children[i], bounds.size);
            omw_rect r = omw_rect_make(x, bounds.origin.y, c.width, bounds.size.height);
            omw_view_layout(root->children[i], r);
            x += c.width + root->spacing;
        }
        break;
    }
    case OMW_VIEW_ZSTACK: {
        for (int i = 0; i < root->nchild; i++) omw_view_layout(root->children[i], bounds);
        break;
    }
    default:
        break;
    }
}

omw_rect omw_view_frame_rect(const omw_view *view) {
    return view ? view->frame : omw_rect_make(0, 0, 0, 0);
}

void omw_view_destroy(omw_view *view) {
    if (!view) return;
    for (int i = 0; i < view->nchild; i++) omw_view_destroy(view->children[i]);
    free(view);
}

omw_view_kind omw_view_kind_of(const omw_view *view) {
    return view ? view->kind : 0;
}

const char *omw_view_text_value(const omw_view *view) {
    return view ? view->text : "";
}

int omw_view_child_count(const omw_view *view) {
    return view ? view->nchild : 0;
}

omw_view *omw_view_child_at(omw_view *view, int index) {
    if (!view || index < 0 || index >= view->nchild) return NULL;
    return view->children[index];
}
