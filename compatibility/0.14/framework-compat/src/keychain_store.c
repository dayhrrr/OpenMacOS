#include "omw_compat.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MAX_ITEMS 128

typedef struct {
    char service[128];
    char account[128];
    unsigned char *secret;
    size_t len;
} kc_item;

static char g_path[512] = "/tmp/openmacos-keychain.db";
static kc_item g_items[MAX_ITEMS];
static int g_n = 0;
static int g_loaded = 0;

static void hex_encode(const unsigned char *in, size_t n, char *out) {
    static const char *h = "0123456789abcdef";
    for (size_t i = 0; i < n; i++) {
        out[i * 2] = h[in[i] >> 4];
        out[i * 2 + 1] = h[in[i] & 15];
    }
    out[n * 2] = 0;
}

static int hex_val(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

static int hex_decode(const char *in, unsigned char **out, size_t *n) {
    size_t L = strlen(in);
    if (L % 2) return -1;
    *n = L / 2;
    *out = malloc(*n ? *n : 1);
    if (!*out) return -1;
    for (size_t i = 0; i < *n; i++) {
        int a = hex_val(in[i * 2]), b = hex_val(in[i * 2 + 1]);
        if (a < 0 || b < 0) { free(*out); return -1; }
        (*out)[i] = (unsigned char)((a << 4) | b);
    }
    return 0;
}

static void persist(void) {
    FILE *f = fopen(g_path, "w");
    if (!f) return;
    for (int i = 0; i < g_n; i++) {
        char *hex = malloc(g_items[i].len * 2 + 1);
        if (!hex) continue;
        hex_encode(g_items[i].secret, g_items[i].len, hex);
        fprintf(f, "%s\t%s\t%s\n", g_items[i].service, g_items[i].account, hex);
        free(hex);
    }
    fclose(f);
}

static void load(void) {
    if (g_loaded) return;
    g_loaded = 1;
    FILE *f = fopen(g_path, "r");
    if (!f) return;
    char line[8192];
    while (fgets(line, sizeof(line), f) && g_n < MAX_ITEMS) {
        char *svc = strtok(line, "\t");
        char *acct = strtok(NULL, "\t");
        char *hex = strtok(NULL, "\t\n");
        if (!svc || !acct || !hex) continue;
        strncpy(g_items[g_n].service, svc, 127);
        strncpy(g_items[g_n].account, acct, 127);
        if (hex_decode(hex, &g_items[g_n].secret, &g_items[g_n].len) == 0) g_n++;
    }
    fclose(f);
}

int omw_keychain_set_path(const char *path) {
    if (!path) return -1;
    strncpy(g_path, path, sizeof(g_path) - 1);
    for (int i = 0; i < g_n; i++) free(g_items[i].secret);
    g_n = 0;
    g_loaded = 0;
    return 0;
}

static int find_idx(const char *service, const char *account) {
    for (int i = 0; i < g_n; i++) {
        if (strcmp(g_items[i].service, service) == 0 && strcmp(g_items[i].account, account) == 0)
            return i;
    }
    return -1;
}

int omw_keychain_add(const char *service, const char *account, const void *secret, size_t len) {
    load();
    if (!service || !account || !secret) return -1;
    if (find_idx(service, account) >= 0) return -2; /* duplicate */
    if (g_n >= MAX_ITEMS) return -1;
    strncpy(g_items[g_n].service, service, 127);
    strncpy(g_items[g_n].account, account, 127);
    g_items[g_n].secret = malloc(len ? len : 1);
    if (!g_items[g_n].secret) return -1;
    memcpy(g_items[g_n].secret, secret, len);
    g_items[g_n].len = len;
    g_n++;
    persist();
    return 0;
}

int omw_keychain_find(const char *service, const char *account, omw_keychain_item *out) {
    load();
    if (!service || !account || !out) return -1;
    int i = find_idx(service, account);
    if (i < 0) return -1;
    memset(out, 0, sizeof(*out));
    strncpy(out->service, g_items[i].service, 127);
    strncpy(out->account, g_items[i].account, 127);
    out->secret = malloc(g_items[i].len + 1);
    if (!out->secret) return -1;
    memcpy(out->secret, g_items[i].secret, g_items[i].len);
    out->secret[g_items[i].len] = 0;
    out->secret_len = g_items[i].len;
    return 0;
}

int omw_keychain_update(const char *service, const char *account, const void *secret, size_t len) {
    load();
    int i = find_idx(service, account);
    if (i < 0) return -1;
    unsigned char *nb = malloc(len ? len : 1);
    if (!nb) return -1;
    memcpy(nb, secret, len);
    free(g_items[i].secret);
    g_items[i].secret = nb;
    g_items[i].len = len;
    persist();
    return 0;
}

int omw_keychain_delete(const char *service, const char *account) {
    load();
    int i = find_idx(service, account);
    if (i < 0) return -1;
    free(g_items[i].secret);
    memmove(&g_items[i], &g_items[i + 1], (size_t)(g_n - i - 1) * sizeof(kc_item));
    g_n--;
    persist();
    return 0;
}

void omw_keychain_item_free(omw_keychain_item *item) {
    if (!item) return;
    free(item->secret);
    item->secret = NULL;
    item->secret_len = 0;
}
