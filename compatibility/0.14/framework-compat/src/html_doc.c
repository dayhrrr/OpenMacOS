#include "omw_compat.h"
#include <ctype.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>

static void append(char **buf, size_t *len, size_t *cap, char c) {
    if (*len + 2 > *cap) {
        *cap = (*cap ? *cap * 2 : 64);
        char *nb = realloc(*buf, *cap);
        if (!nb) return;
        *buf = nb;
    }
    (*buf)[(*len)++] = c;
    (*buf)[*len] = 0;
}

int omw_html_parse(const char *html, omw_html_doc *out) {
    if (!html || !out) return -1;
    memset(out, 0, sizeof(*out));
    const char *t = strstr(html, "<title>");
    if (!t) t = strstr(html, "<TITLE>");
    if (t) {
        t += 7;
        size_t i = 0;
        while (t[i] && t[i] != '<' && i + 1 < sizeof(out->title)) {
            out->title[i] = t[i];
            i++;
        }
        out->title[i] = 0;
    }
    char *text = malloc(1);
    size_t len = 0, cap = 1;
    if (!text) return -1;
    text[0] = 0;
    int in_tag = 0, in_script = 0;
    for (const char *p = html; *p; p++) {
        if (!in_tag && p[0] == '<') {
            in_tag = 1;
            if (!strncasecmp(p, "<script", 7) || !strncasecmp(p, "<style", 6)) in_script = 1;
            if (!strncasecmp(p, "</script", 8) || !strncasecmp(p, "</style", 7)) in_script = 0;
            continue;
        }
        if (in_tag) {
            if (*p == '>') in_tag = 0;
            continue;
        }
        if (in_script) continue;
        if (*p == '&') {
            if (!strncmp(p, "&amp;", 5)) { append(&text, &len, &cap, '&'); p += 4; continue; }
            if (!strncmp(p, "&lt;", 4)) { append(&text, &len, &cap, '<'); p += 3; continue; }
            if (!strncmp(p, "&gt;", 4)) { append(&text, &len, &cap, '>'); p += 3; continue; }
            if (!strncmp(p, "&nbsp;", 6)) { append(&text, &len, &cap, ' '); p += 5; continue; }
        }
        if (isspace((unsigned char)*p)) {
            if (len && text[len - 1] != ' ') append(&text, &len, &cap, ' ');
        } else {
            append(&text, &len, &cap, *p);
        }
    }
    out->text = text;
    return 0;
}

void omw_html_doc_free(omw_html_doc *doc) {
    if (!doc) return;
    free(doc->text);
    doc->text = NULL;
}

int omw_link_metadata(const char *html, char *title, size_t tcap, char *desc, size_t dcap) {
    omw_html_doc doc;
    if (omw_html_parse(html, &doc) != 0) return -1;
    if (title && tcap) {
        strncpy(title, doc.title, tcap - 1);
        title[tcap - 1] = 0;
    }
    if (desc && dcap) {
        strncpy(desc, doc.text ? doc.text : "", dcap - 1);
        desc[dcap - 1] = 0;
    }
    omw_html_doc_free(&doc);
    return 0;
}
