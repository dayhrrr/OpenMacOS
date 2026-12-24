#include "omw_compat.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <zlib.h>

#define MAX_OBJS 4096

typedef struct {
    int num;
    long offset;
    char *body;
    size_t body_len;
    uint8_t *stream;
    size_t stream_len;
} pdf_obj;

struct omw_pdf {
    uint8_t *data;
    size_t len;
    pdf_obj objs[MAX_OBJS];
    int nobj;
    int pages[1024];
    int npages;
    bool encrypted;
};

static const uint8_t *find_bytes(const uint8_t *h, size_t n, const char *needle) {
    size_t m = strlen(needle);
    if (m == 0 || n < m) return NULL;
    for (size_t i = 0; i + m <= n; i++) {
        if (memcmp(h + i, needle, m) == 0) return h + i;
    }
    return NULL;
}

static int parse_int_after(const char *s, const char *key, int *out) {
    const char *p = strstr(s, key);
    if (!p) return -1;
    p += strlen(key);
    while (*p == ' ' || *p == '/') p++;
    *out = atoi(p);
    return 0;
}

static int inflate_buf(const uint8_t *in, size_t in_len, uint8_t **out, size_t *out_len) {
    z_stream zs;
    memset(&zs, 0, sizeof(zs));
    if (inflateInit(&zs) != Z_OK) return -1;
    size_t cap = in_len * 4 + 64;
    uint8_t *buf = malloc(cap);
    if (!buf) { inflateEnd(&zs); return -1; }
    zs.next_in = (Bytef *)in;
    zs.avail_in = (uInt)in_len;
    zs.next_out = buf;
    zs.avail_out = (uInt)cap;
    int rc;
    while ((rc = inflate(&zs, Z_NO_FLUSH)) == Z_OK) {
        if (zs.avail_out == 0) {
            size_t used = cap;
            cap *= 2;
            uint8_t *nb = realloc(buf, cap);
            if (!nb) { free(buf); inflateEnd(&zs); return -1; }
            buf = nb;
            zs.next_out = buf + used;
            zs.avail_out = (uInt)(cap - used);
        }
    }
    if (rc != Z_STREAM_END) { free(buf); inflateEnd(&zs); return -1; }
    *out_len = zs.total_out;
    *out = buf;
    inflateEnd(&zs);
    return 0;
}

static pdf_obj *find_obj(omw_pdf *pdf, int num) {
    for (int i = 0; i < pdf->nobj; i++) if (pdf->objs[i].num == num) return &pdf->objs[i];
    return NULL;
}

static void collect_pages(omw_pdf *pdf, int num, int depth) {
    if (depth > 32 || pdf->npages >= 1024) return;
    pdf_obj *o = find_obj(pdf, num);
    if (!o || !o->body) return;
    if (strstr(o->body, "/Type /Pages") || strstr(o->body, "/Type/Pages")) {
        const char *kids = strstr(o->body, "/Kids");
        if (!kids) return;
        const char *lb = strchr(kids, '[');
        const char *rb = lb ? strchr(lb, ']') : NULL;
        if (!lb || !rb) return;
        const char *p = lb + 1;
        while (p < rb) {
            while (p < rb && (*p < '0' || *p > '9')) p++;
            if (p >= rb) break;
            int kid = atoi(p);
            collect_pages(pdf, kid, depth + 1);
            while (p < rb && *p >= '0' && *p <= '9') p++;
            while (p < rb && *p != 'R' && (*p < '0' || *p > '9')) p++;
            if (p < rb && *p == 'R') p++;
        }
    } else if (strstr(o->body, "/Type /Page") || strstr(o->body, "/Type/Page")) {
        pdf->pages[pdf->npages++] = num;
    }
}

static int load_objects(omw_pdf *pdf) {
    const uint8_t *p = pdf->data;
    const uint8_t *end = pdf->data + pdf->len;
    while (p < end) {
        const uint8_t *obj = find_bytes(p, (size_t)(end - p), " obj");
        if (!obj) break;
        /* walk back to object number */
        const uint8_t *nstart = obj;
        while (nstart > pdf->data && nstart[-1] != '\n' && nstart[-1] != '\r') nstart--;
        int num = atoi((const char *)nstart);
        const uint8_t *body = obj + 4;
        const uint8_t *endobj = find_bytes(body, (size_t)(end - body), "endobj");
        if (!endobj) break;
        if (pdf->nobj < MAX_OBJS && num > 0) {
            pdf_obj *o = &pdf->objs[pdf->nobj++];
            o->num = num;
            o->offset = (long)(nstart - pdf->data);
            o->body_len = (size_t)(endobj - body);
            o->body = malloc(o->body_len + 1);
            if (!o->body) return -1;
            memcpy(o->body, body, o->body_len);
            o->body[o->body_len] = 0;
            const char *st = strstr(o->body, "stream");
            if (st) {
                const uint8_t *sp = (const uint8_t *)st + 6;
                if (*sp == '\r') sp++;
                if (*sp == '\n') sp++;
                const char *es = strstr((const char *)sp, "endstream");
                if (es) {
                    size_t sl = (size_t)((const uint8_t *)es - sp);
                    while (sl && (sp[sl - 1] == '\n' || sp[sl - 1] == '\r')) sl--;
                    if (strstr(o->body, "/FlateDecode")) {
                        if (inflate_buf(sp, sl, &o->stream, &o->stream_len) != 0) {
                            o->stream = malloc(sl);
                            if (o->stream) { memcpy(o->stream, sp, sl); o->stream_len = sl; }
                        }
                    } else {
                        o->stream = malloc(sl + 1);
                        if (o->stream) {
                            memcpy(o->stream, sp, sl);
                            o->stream[sl] = 0;
                            o->stream_len = sl;
                        }
                    }
                }
            }
        }
        p = endobj + 6;
    }
    return pdf->nobj > 0 ? 0 : -1;
}

omw_pdf *omw_pdf_open_mem(const uint8_t *data, size_t len) {
    if (!data || len < 8 || memcmp(data, "%PDF-", 5) != 0) return NULL;
    omw_pdf *pdf = calloc(1, sizeof(*pdf));
    if (!pdf) return NULL;
    pdf->data = malloc(len);
    if (!pdf->data) { free(pdf); return NULL; }
    memcpy(pdf->data, data, len);
    pdf->len = len;
    if (find_bytes(data, len, "/Encrypt")) pdf->encrypted = true;
    if (load_objects(pdf) != 0) { omw_pdf_close(pdf); return NULL; }
    int root = 0;
    const uint8_t *tr = find_bytes(data, len, "trailer");
    if (tr) parse_int_after((const char *)tr, "/Root", &root);
    if (root <= 0) {
        /* fallback: first catalog */
        for (int i = 0; i < pdf->nobj; i++) {
            if (pdf->objs[i].body && strstr(pdf->objs[i].body, "/Catalog")) {
                root = pdf->objs[i].num;
                break;
            }
        }
    }
    pdf_obj *cat = find_obj(pdf, root);
    int pages = 0;
    if (cat && cat->body) parse_int_after(cat->body, "/Pages", &pages);
    if (pages > 0) collect_pages(pdf, pages, 0);
    if (pdf->npages == 0) {
        for (int i = 0; i < pdf->nobj; i++) {
            if (pdf->objs[i].body && (strstr(pdf->objs[i].body, "/Type /Page") || strstr(pdf->objs[i].body, "/Type/Page")) &&
                !strstr(pdf->objs[i].body, "/Pages")) {
                pdf->pages[pdf->npages++] = pdf->objs[i].num;
            }
        }
    }
    return pdf;
}

omw_pdf *omw_pdf_open_path(const char *path) {
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    fseek(f, 0, SEEK_END);
    long n = ftell(f);
    fseek(f, 0, SEEK_SET);
    if (n <= 0) { fclose(f); return NULL; }
    uint8_t *buf = malloc((size_t)n);
    if (!buf) { fclose(f); return NULL; }
    if (fread(buf, 1, (size_t)n, f) != (size_t)n) { free(buf); fclose(f); return NULL; }
    fclose(f);
    omw_pdf *pdf = omw_pdf_open_mem(buf, (size_t)n);
    free(buf);
    return pdf;
}

void omw_pdf_close(omw_pdf *pdf) {
    if (!pdf) return;
    for (int i = 0; i < pdf->nobj; i++) {
        free(pdf->objs[i].body);
        free(pdf->objs[i].stream);
    }
    free(pdf->data);
    free(pdf);
}

int omw_pdf_page_count(const omw_pdf *pdf) { return pdf ? pdf->npages : 0; }
bool omw_pdf_is_encrypted(const omw_pdf *pdf) { return pdf ? pdf->encrypted : false; }

int omw_pdf_page_box(const omw_pdf *pdf, int page_index, omw_rect *media) {
    if (!pdf || !media || page_index < 0 || page_index >= pdf->npages) return -1;
    pdf_obj *o = find_obj((omw_pdf *)pdf, pdf->pages[page_index]);
    if (!o || !o->body) return -1;
    const char *mb = strstr(o->body, "/MediaBox");
    if (!mb) {
        *media = omw_rect_make(0, 0, 612, 792);
        return 0;
    }
    const char *lb = strchr(mb, '[');
    if (!lb) return -1;
    double x1, y1, x2, y2;
    if (sscanf(lb + 1, "%lf %lf %lf %lf", &x1, &y1, &x2, &y2) != 4) return -1;
    *media = omw_rect_make(x1, y1, x2 - x1, y2 - y1);
    return 0;
}

static void append_pdf_string(char **out, size_t *len, size_t *cap, const char *s, size_t n) {
    if (*len + n + 2 > *cap) {
        *cap = (*len + n + 2) * 2;
        char *nb = realloc(*out, *cap);
        if (!nb) return;
        *out = nb;
    }
    memcpy(*out + *len, s, n);
    *len += n;
    (*out)[*len] = 0;
}

static char *extract_text_stream(const uint8_t *s, size_t n) {
    char *out = malloc(1);
    size_t len = 0, cap = 1;
    if (!out) return NULL;
    out[0] = 0;
    for (size_t i = 0; i < n; i++) {
        if (s[i] == '(') {
            i++;
            char buf[1024];
            size_t b = 0;
            while (i < n && s[i] != ')' && b + 1 < sizeof(buf)) {
                if (s[i] == '\\' && i + 1 < n) {
                    i++;
                    buf[b++] = (char)s[i++];
                } else {
                    buf[b++] = (char)s[i++];
                }
            }
            if (b) {
                if (len) append_pdf_string(&out, &len, &cap, " ", 1);
                append_pdf_string(&out, &len, &cap, buf, b);
            }
        }
    }
    return out;
}

char *omw_pdf_page_text(const omw_pdf *pdf, int page_index) {
    if (!pdf || page_index < 0 || page_index >= pdf->npages) return NULL;
    pdf_obj *page = find_obj((omw_pdf *)pdf, pdf->pages[page_index]);
    if (!page || !page->body) return NULL;
    int contents = 0;
    parse_int_after(page->body, "/Contents", &contents);
    pdf_obj *c = find_obj((omw_pdf *)pdf, contents);
    if (!c || !c->stream) {
        char *empty = malloc(1);
        if (empty) empty[0] = 0;
        return empty;
    }
    return extract_text_stream(c->stream, c->stream_len);
}

char *omw_pdf_document_text(const omw_pdf *pdf) {
    if (!pdf) return NULL;
    char *all = malloc(1);
    size_t len = 0, cap = 1;
    if (!all) return NULL;
    all[0] = 0;
    for (int i = 0; i < pdf->npages; i++) {
        char *t = omw_pdf_page_text(pdf, i);
        if (t && t[0]) {
            if (len) append_pdf_string(&all, &len, &cap, "\n", 1);
            append_pdf_string(&all, &len, &cap, t, strlen(t));
        }
        free(t);
    }
    return all;
}

int omw_pdf_build_minimal(const char *text, uint8_t **out, size_t *out_len) {
    if (!text || !out || !out_len) return -1;
    char stream[1024];
    snprintf(stream, sizeof(stream), "BT /F1 12 Tf 72 720 Td (%s) Tj ET\n", text);
    int slen = (int)strlen(stream);
    char body[4096];
    int n = snprintf(body, sizeof(body),
        "%%PDF-1.1\n"
        "1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n"
        "2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj\n"
        "3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >> endobj\n"
        "4 0 obj << /Length %d >> stream\n%s"
        "endstream endobj\n"
        "5 0 obj << /Type /Font /Subtype /Type1 /BaseFont /Helvetica >> endobj\n",
        slen, stream);
    /* recompute xref from assembled body by scanning objects */
    long offsets[6] = {0};
    const char *p = body;
    for (int i = 1; i <= 5; i++) {
        char key[16];
        snprintf(key, sizeof(key), "%d 0 obj", i);
        const char *f = strstr(p, key);
        offsets[i] = f ? (long)(f - body) : 0;
    }
    char xref[1024];
    int xn = snprintf(xref, sizeof(xref),
        "xref\n0 6\n0000000000 65535 f \n"
        "%010ld 00000 n \n%010ld 00000 n \n%010ld 00000 n \n%010ld 00000 n \n%010ld 00000 n \n"
        "trailer << /Size 6 /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n",
        offsets[1], offsets[2], offsets[3], offsets[4], offsets[5], n);
    size_t total = (size_t)n + (size_t)xn;
    uint8_t *buf = malloc(total);
    if (!buf) return -1;
    memcpy(buf, body, (size_t)n);
    memcpy(buf + n, xref, (size_t)xn);
    *out = buf;
    *out_len = total;
    return 0;
}
