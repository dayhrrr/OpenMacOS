#include "omw_compat.h"
#include <string.h>
#include <strings.h>
#include <ctype.h>

static const omw_uttype kTypes[] = {
    {"public.item", NULL, NULL, NULL},
    {"public.content", NULL, NULL, "public.item"},
    {"public.data", NULL, NULL, "public.item"},
    {"public.text", "text/plain", "txt", "public.content"},
    {"public.plain-text", "text/plain", "txt", "public.text"},
    {"public.utf8-plain-text", "text/plain;charset=utf-8", "txt", "public.plain-text"},
    {"public.html", "text/html", "html", "public.text"},
    {"public.xml", "application/xml", "xml", "public.text"},
    {"public.json", "application/json", "json", "public.text"},
    {"public.source-code", NULL, NULL, "public.text"},
    {"public.image", NULL, NULL, "public.content"},
    {"public.png", "image/png", "png", "public.image"},
    {"public.jpeg", "image/jpeg", "jpg", "public.image"},
    {"public.tiff", "image/tiff", "tiff", "public.image"},
    {"com.compuserve.gif", "image/gif", "gif", "public.image"},
    {"public.audio", NULL, NULL, "public.content"},
    {"public.mp3", "audio/mpeg", "mp3", "public.audio"},
    {"com.microsoft.waveform-audio", "audio/wav", "wav", "public.audio"},
    {"public.movie", NULL, NULL, "public.content"},
    {"public.mpeg-4", "video/mp4", "mp4", "public.movie"},
    {"com.adobe.pdf", "application/pdf", "pdf", "public.content"},
    {"public.zip-archive", "application/zip", "zip", "public.data"},
    {"public.executable", NULL, NULL, "public.data"},
    {"com.apple.application-bundle", NULL, "app", "public.executable"},
    {"public.folder", NULL, NULL, "public.item"},
    {"public.url", NULL, NULL, "public.item"},
};

size_t omw_uttype_count(void) { return sizeof(kTypes) / sizeof(kTypes[0]); }
const omw_uttype *omw_uttype_at(size_t index) {
    return index < omw_uttype_count() ? &kTypes[index] : NULL;
}

const omw_uttype *omw_uttype_find(const char *identifier) {
    if (!identifier) return NULL;
    for (size_t i = 0; i < omw_uttype_count(); i++) {
        if (strcmp(kTypes[i].identifier, identifier) == 0) return &kTypes[i];
    }
    return NULL;
}

static void lower_copy(char *dst, size_t cap, const char *src) {
    size_t i = 0;
    if (!src) { dst[0] = 0; return; }
    if (src[0] == '.') src++;
    for (; src[i] && i + 1 < cap; i++) dst[i] = (char)tolower((unsigned char)src[i]);
    dst[i] = 0;
}

const omw_uttype *omw_uttype_for_extension(const char *ext) {
    char e[32];
    lower_copy(e, sizeof(e), ext);
    if (strcmp(e, "jpeg") == 0) strcpy(e, "jpg");
    if (strcmp(e, "htm") == 0) strcpy(e, "html");
    for (size_t i = 0; i < omw_uttype_count(); i++) {
        if (kTypes[i].extension && strcmp(kTypes[i].extension, e) == 0) return &kTypes[i];
    }
    return NULL;
}

const omw_uttype *omw_uttype_for_mime(const char *mime) {
    if (!mime) return NULL;
    for (size_t i = 0; i < omw_uttype_count(); i++) {
        if (kTypes[i].mime && strcasecmp(kTypes[i].mime, mime) == 0) return &kTypes[i];
    }
    return NULL;
}

bool omw_uttype_conforms(const char *identifier, const char *parent) {
    if (!identifier || !parent) return false;
    if (strcmp(identifier, parent) == 0) return true;
    const omw_uttype *t = omw_uttype_find(identifier);
    int guard = 0;
    while (t && t->parent && guard++ < 16) {
        if (strcmp(t->parent, parent) == 0) return true;
        t = omw_uttype_find(t->parent);
    }
    return false;
}
