#include "omw_compat.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Shared local stores for frameworks that cannot reach Apple services. */

#define MAX_REC 64

typedef struct {
    char id[40];
    char kind[32];
    char name[64];
    char value[128];
} rec;

static rec g_accounts[MAX_REC]; static int g_nacc;
static rec g_contacts[MAX_REC]; static int g_ncon;
static rec g_health[MAX_REC]; static int g_nhl;
static rec g_home[MAX_REC]; static int g_nhome;
static rec g_passes[MAX_REC]; static int g_npass;

static int add_rec(rec *arr, int *n, const char *kind, const char *name, const char *value) {
    if (*n >= MAX_REC || !name) return -1;
    rec *r = &arr[(*n)++];
    memset(r, 0, sizeof(*r));
    snprintf(r->id, sizeof(r->id), "%s-%d", kind, *n);
    strncpy(r->kind, kind, 31);
    strncpy(r->name, name, 63);
    if (value) strncpy(r->value, value, 127);
    return 0;
}

int omw_account_add(const char *username, const char *type) {
    return add_rec(g_accounts, &g_nacc, type ? type : "local", username, "");
}
int omw_account_count(void) { return g_nacc; }
const char *omw_account_username_at(int i) {
    return (i >= 0 && i < g_nacc) ? g_accounts[i].name : "";
}

int omw_contact_add(const char *given, const char *family) {
    char name[128];
    omw_person_name_format(given, "", family, name, sizeof(name));
    return add_rec(g_contacts, &g_ncon, "contact", name, "");
}
int omw_contact_count(void) { return g_ncon; }
const char *omw_contact_name_at(int i) {
    return (i >= 0 && i < g_ncon) ? g_contacts[i].name : "";
}

int omw_health_add_sample(const char *type, double value) {
    char buf[64];
    snprintf(buf, sizeof(buf), "%.3f", value);
    return add_rec(g_health, &g_nhl, type ? type : "sample", type ? type : "sample", buf);
}
int omw_health_count(void) { return g_nhl; }

int omw_home_add_accessory(const char *name) {
    return add_rec(g_home, &g_nhome, "accessory", name, "local");
}
int omw_home_count(void) { return g_nhome; }

int omw_pass_add(const char *serial, const char *desc) {
    return add_rec(g_passes, &g_npass, "pass", serial, desc);
}
int omw_pass_count(void) { return g_npass; }

int omw_cloudkit_available(void) { return 0; }
int omw_pushkit_available(void) { return 0; }
int omw_storekit_available(void) { return 0; }

int omw_networkext_status(char *out, size_t cap) {
    if (!out || !cap) return -1;
    omw_nw_path p;
    if (omw_nw_path_snapshot(&p) != 0) return -1;
    snprintf(out, cap, "satisfied=%d iface=%s", p.satisfied ? 1 : 0, p.primary);
    return 0;
}

int omw_social_compose(const char *service, const char *text) {
    (void)service;
    return text && text[0] ? 0 : -1;
}

int omw_shazam_available(void) { return 0; }
int omw_musickit_available(void) { return 0; }
int omw_translation_available(void) { return 0; }

int omw_fileprovider_list(const char *path, char *out, size_t cap) {
    if (!path || !out || !cap) return -1;
    snprintf(out, cap, "local:%s", path);
    return 0;
}

int omw_multipeer_available(void) { return 0; }
int omw_replaykit_available(void) { return 0; }
int omw_screencapture_allowed(void) { return 0; }
