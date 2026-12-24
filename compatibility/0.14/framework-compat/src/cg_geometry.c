#include "omw_compat.h"
#include <math.h>

omw_point omw_point_make(omw_float x, omw_float y) {
    omw_point p = {x, y};
    return p;
}

omw_size omw_size_make(omw_float w, omw_float h) {
    omw_size s = {w, h};
    return s;
}

omw_rect omw_rect_make(omw_float x, omw_float y, omw_float w, omw_float h) {
    omw_rect r = {{x, y}, {w, h}};
    return r;
}

omw_rect omw_rect_standardize(omw_rect r) {
    if (r.size.width < 0) {
        r.origin.x += r.size.width;
        r.size.width = -r.size.width;
    }
    if (r.size.height < 0) {
        r.origin.y += r.size.height;
        r.size.height = -r.size.height;
    }
    return r;
}

bool omw_rect_is_empty(omw_rect r) {
    r = omw_rect_standardize(r);
    return r.size.width <= 0 || r.size.height <= 0;
}

bool omw_rect_contains_point(omw_rect r, omw_point p) {
    r = omw_rect_standardize(r);
    return p.x >= r.origin.x && p.y >= r.origin.y &&
           p.x < r.origin.x + r.size.width &&
           p.y < r.origin.y + r.size.height;
}

bool omw_rect_intersects(omw_rect a, omw_rect b) {
    return !omw_rect_is_empty(omw_rect_intersection(a, b));
}

omw_rect omw_rect_intersection(omw_rect a, omw_rect b) {
    a = omw_rect_standardize(a);
    b = omw_rect_standardize(b);
    omw_float x1 = a.origin.x > b.origin.x ? a.origin.x : b.origin.x;
    omw_float y1 = a.origin.y > b.origin.y ? a.origin.y : b.origin.y;
    omw_float x2a = a.origin.x + a.size.width;
    omw_float x2b = b.origin.x + b.size.width;
    omw_float y2a = a.origin.y + a.size.height;
    omw_float y2b = b.origin.y + b.size.height;
    omw_float x2 = x2a < x2b ? x2a : x2b;
    omw_float y2 = y2a < y2b ? y2a : y2b;
    if (x2 <= x1 || y2 <= y1) {
        return omw_rect_make(0, 0, 0, 0);
    }
    return omw_rect_make(x1, y1, x2 - x1, y2 - y1);
}

omw_rect omw_rect_union(omw_rect a, omw_rect b) {
    if (omw_rect_is_empty(a)) return omw_rect_standardize(b);
    if (omw_rect_is_empty(b)) return omw_rect_standardize(a);
    a = omw_rect_standardize(a);
    b = omw_rect_standardize(b);
    omw_float x1 = a.origin.x < b.origin.x ? a.origin.x : b.origin.x;
    omw_float y1 = a.origin.y < b.origin.y ? a.origin.y : b.origin.y;
    omw_float x2a = a.origin.x + a.size.width;
    omw_float x2b = b.origin.x + b.size.width;
    omw_float y2a = a.origin.y + a.size.height;
    omw_float y2b = b.origin.y + b.size.height;
    omw_float x2 = x2a > x2b ? x2a : x2b;
    omw_float y2 = y2a > y2b ? y2a : y2b;
    return omw_rect_make(x1, y1, x2 - x1, y2 - y1);
}

omw_rect omw_rect_inset(omw_rect r, omw_float dx, omw_float dy) {
    r = omw_rect_standardize(r);
    return omw_rect_make(r.origin.x + dx, r.origin.y + dy,
                         r.size.width - 2 * dx, r.size.height - 2 * dy);
}

omw_rect omw_rect_offset(omw_rect r, omw_float dx, omw_float dy) {
    r.origin.x += dx;
    r.origin.y += dy;
    return r;
}

omw_affine omw_affine_identity(void) {
    omw_affine t = {1, 0, 0, 1, 0, 0};
    return t;
}

omw_affine omw_affine_concat(omw_affine a, omw_affine b) {
    omw_affine r;
    r.a = a.a * b.a + a.b * b.c;
    r.b = a.a * b.b + a.b * b.d;
    r.c = a.c * b.a + a.d * b.c;
    r.d = a.c * b.b + a.d * b.d;
    r.tx = a.tx * b.a + a.ty * b.c + b.tx;
    r.ty = a.tx * b.b + a.ty * b.d + b.ty;
    return r;
}

omw_affine omw_affine_translate(omw_affine t, omw_float tx, omw_float ty) {
    omw_affine m = {1, 0, 0, 1, tx, ty};
    return omw_affine_concat(t, m);
}

omw_affine omw_affine_scale(omw_affine t, omw_float sx, omw_float sy) {
    omw_affine m = {sx, 0, 0, sy, 0, 0};
    return omw_affine_concat(t, m);
}

omw_affine omw_affine_rotate(omw_affine t, omw_float radians) {
    omw_float c = cos(radians), s = sin(radians);
    omw_affine m = {c, s, -s, c, 0, 0};
    return omw_affine_concat(t, m);
}

bool omw_affine_invert(omw_affine t, omw_affine *out) {
    omw_float det = t.a * t.d - t.b * t.c;
    if (fabs(det) < 1e-12) return false;
    out->a = t.d / det;
    out->b = -t.b / det;
    out->c = -t.c / det;
    out->d = t.a / det;
    out->tx = (t.c * t.ty - t.d * t.tx) / det;
    out->ty = (t.b * t.tx - t.a * t.ty) / det;
    return true;
}

omw_point omw_point_apply_affine(omw_point p, omw_affine t) {
    return omw_point_make(p.x * t.a + p.y * t.c + t.tx,
                          p.x * t.b + p.y * t.d + t.ty);
}

omw_rect omw_rect_apply_affine(omw_rect r, omw_affine t) {
    r = omw_rect_standardize(r);
    omw_point p1 = omw_point_apply_affine(r.origin, t);
    omw_point p2 = omw_point_apply_affine(omw_point_make(r.origin.x + r.size.width, r.origin.y), t);
    omw_point p3 = omw_point_apply_affine(omw_point_make(r.origin.x, r.origin.y + r.size.height), t);
    omw_point p4 = omw_point_apply_affine(omw_point_make(r.origin.x + r.size.width, r.origin.y + r.size.height), t);
    omw_float minx = p1.x, maxx = p1.x, miny = p1.y, maxy = p1.y;
    omw_point pts[3] = {p2, p3, p4};
    for (int i = 0; i < 3; i++) {
        if (pts[i].x < minx) minx = pts[i].x;
        if (pts[i].x > maxx) maxx = pts[i].x;
        if (pts[i].y < miny) miny = pts[i].y;
        if (pts[i].y > maxy) maxy = pts[i].y;
    }
    return omw_rect_make(minx, miny, maxx - minx, maxy - miny);
}

bool omw_affine_is_identity(omw_affine t) {
    return t.a == 1 && t.b == 0 && t.c == 0 && t.d == 1 && t.tx == 0 && t.ty == 0;
}
