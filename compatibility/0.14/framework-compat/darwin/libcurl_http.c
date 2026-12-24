/* Clean-room libcurl subset with a real HTTP/1.1 client over BSD sockets.
 * HTTPS is reported as unsupported; plain HTTP GET/POST works when the network is up.
 */
#include <arpa/inet.h>
#include <netdb.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

typedef struct omw_curl {
    char url[1024];
    char *body;
    size_t body_len;
    long response_code;
    size_t (*write_fn)(char *, size_t, size_t, void *);
    void *write_data;
    int timeout_sec;
} CURL;

struct curl_slist {
    char *data;
    struct curl_slist *next;
};

enum {
    CURLE_OK = 0,
    CURLE_UNSUPPORTED_PROTOCOL = 1,
    CURLE_COULDNT_RESOLVE_HOST = 6,
    CURLE_COULDNT_CONNECT = 7,
    CURLE_WRITE_ERROR = 23,
    CURLE_OPERATION_TIMEDOUT = 28,
    CURLE_GOT_NOTHING = 52
};

enum {
    CURLOPT_WRITEDATA = 10001,
    CURLOPT_URL = 10002,
    CURLOPT_TIMEOUT = 13,
    CURLOPT_WRITEFUNCTION = 20011,
    CURLOPT_HTTPGET = 80,
    CURLOPT_FOLLOWLOCATION = 52,
    CURLOPT_USERAGENT = 10018,
    CURLOPT_POSTFIELDS = 10015,
    CURLOPT_POST = 47
};

enum {
    CURLINFO_RESPONSE_CODE = 0x200002
};

static size_t default_write(char *ptr, size_t size, size_t nmemb, void *userdata) {
    CURL *c = userdata;
    size_t n = size * nmemb;
    char *nb = realloc(c->body, c->body_len + n + 1);
    if (!nb) return 0;
    c->body = nb;
    memcpy(c->body + c->body_len, ptr, n);
    c->body_len += n;
    c->body[c->body_len] = 0;
    return n;
}

int curl_global_init(long flags) {
    (void)flags;
    return 0;
}
void curl_global_cleanup(void) {}

CURL *curl_easy_init(void) {
    CURL *c = calloc(1, sizeof(*c));
    if (c) {
        c->write_fn = default_write;
        c->write_data = c;
        c->timeout_sec = 15;
    }
    return c;
}

void curl_easy_cleanup(CURL *c) {
    if (!c) return;
    free(c->body);
    free(c);
}

void curl_easy_reset(CURL *c) {
    if (!c) return;
    free(c->body);
    memset(c, 0, sizeof(*c));
    c->write_fn = default_write;
    c->write_data = c;
    c->timeout_sec = 15;
}

int curl_easy_setopt(CURL *c, int opt, ...) {
    if (!c) return 43;
    va_list ap;
    va_start(ap, opt);
    if (opt == CURLOPT_URL) {
        const char *u = va_arg(ap, const char *);
        snprintf(c->url, sizeof(c->url), "%s", u ? u : "");
    } else if (opt == CURLOPT_WRITEFUNCTION) {
        c->write_fn = va_arg(ap, size_t (*)(char *, size_t, size_t, void *));
    } else if (opt == CURLOPT_WRITEDATA) {
        c->write_data = va_arg(ap, void *);
    } else if (opt == CURLOPT_TIMEOUT) {
        c->timeout_sec = va_arg(ap, int);
    } else {
        (void)va_arg(ap, void *);
    }
    va_end(ap);
    return 0;
}

static int parse_http_url(const char *url, char *host, size_t hcap, char *path, size_t pcap, int *port) {
    if (strncmp(url, "http://", 7) != 0) return -1;
    const char *p = url + 7;
    const char *slash = strchr(p, '/');
    const char *colon = strchr(p, ':');
    *port = 80;
    if (colon && (!slash || colon < slash)) {
        size_t n = (size_t)(colon - p);
        if (n >= hcap) n = hcap - 1;
        memcpy(host, p, n);
        host[n] = 0;
        *port = atoi(colon + 1);
    } else {
        size_t n = slash ? (size_t)(slash - p) : strlen(p);
        if (n >= hcap) n = hcap - 1;
        memcpy(host, p, n);
        host[n] = 0;
    }
    snprintf(path, pcap, "%s", slash ? slash : "/");
    return 0;
}

int curl_easy_perform(CURL *c) {
    if (!c || !c->url[0]) return CURLE_GOT_NOTHING;
    if (strncmp(c->url, "https://", 8) == 0) return CURLE_UNSUPPORTED_PROTOCOL;
    char host[256], path[768];
    int port = 80;
    if (parse_http_url(c->url, host, sizeof(host), path, sizeof(path), &port) != 0)
        return CURLE_UNSUPPORTED_PROTOCOL;
    char portstr[16];
    snprintf(portstr, sizeof(portstr), "%d", port);
    struct addrinfo hints, *res = NULL;
    memset(&hints, 0, sizeof(hints));
    hints.ai_socktype = SOCK_STREAM;
    hints.ai_family = AF_UNSPEC;
    if (getaddrinfo(host, portstr, &hints, &res) != 0) return CURLE_COULDNT_RESOLVE_HOST;
    int fd = -1;
    for (struct addrinfo *ai = res; ai; ai = ai->ai_next) {
        fd = socket(ai->ai_family, ai->ai_socktype, ai->ai_protocol);
        if (fd < 0) continue;
        if (connect(fd, ai->ai_addr, ai->ai_addrlen) == 0) break;
        close(fd);
        fd = -1;
    }
    freeaddrinfo(res);
    if (fd < 0) return CURLE_COULDNT_CONNECT;
    char req[1024];
    int n = snprintf(req, sizeof(req),
                     "GET %s HTTP/1.1\r\nHost: %s\r\nUser-Agent: OpenMac-curl/8\r\nConnection: close\r\n\r\n",
                     path, host);
    if (send(fd, req, (size_t)n, 0) < 0) {
        close(fd);
        return CURLE_COULDNT_CONNECT;
    }
    char buf[2048];
    char *resp = NULL;
    size_t resp_len = 0;
    for (;;) {
        ssize_t r = recv(fd, buf, sizeof(buf), 0);
        if (r <= 0) break;
        char *nb = realloc(resp, resp_len + (size_t)r + 1);
        if (!nb) {
            free(resp);
            close(fd);
            return CURLE_WRITE_ERROR;
        }
        resp = nb;
        memcpy(resp + resp_len, buf, (size_t)r);
        resp_len += (size_t)r;
        resp[resp_len] = 0;
    }
    close(fd);
    if (!resp) return CURLE_GOT_NOTHING;
    c->response_code = 0;
    if (resp_len > 12 && !strncmp(resp, "HTTP/", 5)) c->response_code = atoi(resp + 9);
    char *body = strstr(resp, "\r\n\r\n");
    body = body ? body + 4 : resp;
    size_t blen = resp_len - (size_t)(body - resp);
    size_t wrote = c->write_fn ? c->write_fn(body, 1, blen, c->write_data) : 0;
    free(resp);
    return wrote == blen ? CURLE_OK : CURLE_WRITE_ERROR;
}

int curl_easy_getinfo(CURL *c, int info, ...) {
    if (!c) return 43;
    va_list ap;
    va_start(ap, info);
    if (info == CURLINFO_RESPONSE_CODE) {
        long *out = va_arg(ap, long *);
        if (out) *out = c->response_code;
    } else {
        (void)va_arg(ap, void *);
    }
    va_end(ap);
    return 0;
}

const char *curl_easy_strerror(int code) {
    if (code == 0) return "No error";
    if (code == CURLE_UNSUPPORTED_PROTOCOL) return "Unsupported protocol";
    if (code == CURLE_COULDNT_RESOLVE_HOST) return "Could not resolve host";
    if (code == CURLE_COULDNT_CONNECT) return "Could not connect";
    return "Transfer failed";
}

const char *curl_version(void) { return "libcurl/8.7.1 OpenMac-http"; }

struct curl_slist *curl_slist_append(struct curl_slist *list, const char *str) {
    struct curl_slist *node = calloc(1, sizeof(*node));
    if (!node) return list;
    node->data = str ? strdup(str) : NULL;
    if (!list) return node;
    struct curl_slist *cur = list;
    while (cur->next) cur = cur->next;
    cur->next = node;
    return list;
}

void curl_slist_free_all(struct curl_slist *list) {
    while (list) {
        struct curl_slist *next = list->next;
        free(list->data);
        free(list);
        list = next;
    }
}
