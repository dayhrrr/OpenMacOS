#include <stdarg.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>

typedef struct omw_curl { int dummy; } CURL;
struct curl_slist { char *data; struct curl_slist *next; };

int curl_global_init(long flags) { (void)flags; return 0; }
void curl_global_cleanup(void) {}
CURL *curl_easy_init(void) { return (CURL *)calloc(1, sizeof(CURL)); }
void curl_easy_cleanup(CURL *c) { free(c); }
void curl_easy_reset(CURL *c) { (void)c; }
int curl_easy_setopt(CURL *c, int opt, ...) { (void)c; (void)opt; return 0; }
int curl_easy_perform(CURL *c) { (void)c; return 7; /* CURLE_COULDNT_CONNECT */ }
int curl_easy_getinfo(CURL *c, int info, ...) { (void)c; (void)info; return 43; }
const char *curl_easy_strerror(int code) { return code == 0 ? "No error" : "Offline/unsupported in OpenMac"; }
const char *curl_version(void) { return "libcurl/8.7.1 OpenMac-compat"; }
struct curl_slist *curl_slist_append(struct curl_slist *list, const char *str)
{
    struct curl_slist *node = (struct curl_slist *)calloc(1, sizeof(*node));
    if (!node) return NULL;
    node->data = str ? strdup(str) : NULL;
    if (!list) return node;
    struct curl_slist *cur = list;
    while (cur->next) cur = cur->next;
    cur->next = node;
    return list;
}
void curl_slist_free_all(struct curl_slist *list)
{
    while (list) {
        struct curl_slist *next = list->next;
        free(list->data);
        free(list);
        list = next;
    }
}
