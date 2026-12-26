/*
 * The C side of the library: tailcat.h's functions as Go's libtailcat has them (cmd/libtailcat/main.go), over the
 * tcb_* functions of api.blood. Only what Blood's exports cannot do is here: NULL, malloc'd strings, and a thread's start.
 *
 * tcb_* answer a status and one more: 0 means that the call trapped.
 */
#include <pthread.h>
#include <stdlib.h>
#include <string.h>

#include "tailcat.h"

typedef struct { uint64_t n, text; } reply; /* api.blood's `out` */
#define OUT(r) (uint64_t *)&(r), 2

extern uint64_t tcb_text(uint64_t h, uint8_t *into, size_t len);
extern void tcb_work(uint64_t h);
extern int32_t tcb_token_new(int64_t ns, uint64_t *out, size_t n);
extern int32_t tcb_token_cancel(uint64_t h, uint64_t *out, size_t n);
extern int32_t tcb_close(uint64_t h, uint64_t *out, size_t n);
extern int32_t tcb_client_new(const uint8_t *json, size_t len, uint64_t *out, size_t n);
extern int32_t tcb_server_new(const uint8_t *json, size_t len, uint64_t *out, size_t n);
extern int32_t tcb_client_dial(uint64_t h, uint64_t token, uint16_t port, int32_t network, uint64_t *out, size_t n);
extern int32_t tcb_server_start(uint64_t h, uint64_t token, uint64_t *out, size_t n);
extern int32_t tcb_server_listen(uint64_t h, uint64_t token, uint16_t port, int32_t network, uint64_t *out, size_t n);
extern int32_t tcb_listener_accept(uint64_t h, uint64_t token, uint64_t *out, size_t n);
extern int32_t tcb_conn_read(uint64_t h, uint64_t token, uint8_t *into, size_t len, uint64_t *out, size_t n);
extern int32_t tcb_conn_write(uint64_t h, uint64_t token, const uint8_t *data, size_t len, uint64_t *out, size_t n);
extern int32_t tcb_conn_close_write(uint64_t h, uint64_t token, uint64_t *out, size_t n);
extern int32_t tcb_conn_readable(uint64_t h, uint64_t *out, size_t n);
extern int32_t tcb_info(uint64_t h, uint64_t token, uint64_t *out, size_t n);
extern int32_t tcb_client_ping(uint64_t h, uint64_t token, uint64_t *out, size_t n);
extern int32_t tcb_client_disco_ping(uint64_t h, uint64_t token, uint64_t *out, size_t n);
extern int32_t tcb_server_allow_client(uint64_t h, uint64_t token, const uint8_t *key, size_t len, uint64_t *out, size_t n);
extern int32_t tcb_drain(uint64_t h, uint64_t token, uint64_t *out, size_t n);
extern int32_t tcb_address_parse(const uint8_t *address, size_t len, uint64_t *out, size_t n);
extern int32_t tcb_address_resolve(uint64_t token, const uint8_t *address, size_t len, uint64_t *out, size_t n);
extern int32_t tcb_key_generate(uint64_t *out, size_t n);

/* ---- a peer's thread */

typedef struct { pthread_t id; uint64_t h; } thread;

static void *run(void *t) {
#ifdef __APPLE__
    pthread_setname_np("tailcat");
#endif
    tcb_work(((thread *)t)->h);
    return NULL;
}

uint64_t tcb_thread_begin(uint64_t h) {
    thread *t = malloc(sizeof *t);
    if (!t) return 0;
    t->h = h;
    /* As much as Linux gives and Blood's own threads have; macOS would give 512 KiB. */
    pthread_attr_t a;
    pthread_attr_init(&a);
    pthread_attr_setstacksize(&a, 8 << 20);
    int bad = pthread_create(&t->id, &a, run, t);
    pthread_attr_destroy(&a);
    if (bad) { free(t); return 0; }
    return (uint64_t)(uintptr_t)t;
}

void tcb_thread_join(uint64_t at) {
    thread *t = (thread *)(uintptr_t)at;
    pthread_join(t->id, NULL);
    free(t);
}

/* ---- answers */

/* A text that Blood kept for us; NULL if there is none, or no memory. */
static char *text(uint64_t h) {
    if (!h) return NULL;
    uint64_t n = tcb_text(h, NULL, 0);
    char *s = n ? malloc(n) : NULL;
    if (!s) return NULL;
    tcb_text(h, (uint8_t *)s, n - 1);
    s[n - 1] = 0;
    return s;
}

static char *copy(const char *s) {
    char *c = malloc(strlen(s) + 1);
    return c ? strcpy(c, s) : NULL;
}

/* The status, and the message if it is not TC_OK. */
static int32_t end(int32_t got, reply *r, char **error) {
    if (error) *error = NULL;
    if (got == TC_OK + 1) return TC_OK;
    char *why = got ? text(r->text) : copy("internal tailcat failure");
    if (error) *error = why; else free(why);
    return got ? got - 1 : TC_FAILURE;
}

static int32_t invalid(char **error) {
    if (error) *error = copy("invalid argument");
    return TC_INVALID_ARGUMENT;
}

static int32_t number(int32_t got, reply *r, uint64_t *out, char **error) {
    int32_t s = end(got, r, error);
    if (s == TC_OK) *out = r->n;
    return s;
}

static int32_t string(int32_t got, reply *r, char **out, char **error) {
    int32_t s = end(got, r, error);
    if (s != TC_OK) return s;
    if (!(*out = text(r->text))) {
        if (error) *error = copy("no memory");
        return TC_FAILURE;
    }
    return TC_OK;
}

#define STR(s) (const uint8_t *)((s) ? (s) : ""), (s) ? strlen(s) : 0

/* ---- the interface */

uint32_t tc_abi_version(void) { return 1; }

void tc_free(void *p) { free(p); }

int32_t tc_build_info(char **out, char **error) {
    if (!out) return invalid(error);
    if (error) *error = NULL;
    *out = copy("{\"abi_version\":1,\"go\":null}");
    return *out ? TC_OK : TC_FAILURE;
}

int32_t tc_token_new(int64_t ns, tc_token *out, char **error) {
    if (!out) return invalid(error);
    *out = 0;
    reply r = {0};
    return number(tcb_token_new(ns, OUT(r)), &r, out, error);
}

int32_t tc_token_cancel(tc_token t, char **error) {
    reply r = {0};
    return end(tcb_token_cancel(t, OUT(r)), &r, error);
}

int32_t tc_close(tc_handle h, char **error) {
    reply r = {0};
    return end(tcb_close(h, OUT(r)), &r, error);
}

int32_t tc_client_new(char *config, tc_handle *out, char **error) {
    if (!out) return invalid(error);
    *out = 0;
    reply r = {0};
    return number(tcb_client_new(STR(config), OUT(r)), &r, out, error);
}

int32_t tc_server_new(char *config, tc_handle *out, char **error) {
    if (!out) return invalid(error);
    *out = 0;
    reply r = {0};
    return number(tcb_server_new(STR(config), OUT(r)), &r, out, error);
}

int32_t tc_client_dial(tc_handle h, tc_token t, uint16_t port, int32_t network, tc_handle *out, char **error) {
    if (!out) return invalid(error);
    *out = 0;
    reply r = {0};
    return number(tcb_client_dial(h, t, port, network, OUT(r)), &r, out, error);
}

int32_t tc_server_start(tc_handle h, tc_token t, char **error) {
    reply r = {0};
    return end(tcb_server_start(h, t, OUT(r)), &r, error);
}

int32_t tc_server_listen(tc_handle h, tc_token t, uint16_t port, int32_t network, tc_handle *out, char **error) {
    if (!out) return invalid(error);
    *out = 0;
    reply r = {0};
    return number(tcb_server_listen(h, t, port, network, OUT(r)), &r, out, error);
}

int32_t tc_listener_accept(tc_handle h, tc_token t, tc_handle *out, char **error) {
    if (!out) return invalid(error);
    *out = 0;
    reply r = {0};
    return number(tcb_listener_accept(h, t, OUT(r)), &r, out, error);
}

int32_t tc_conn_read(tc_handle h, tc_token t, void *buffer, size_t capacity, size_t *count, char **error) {
    if (!count) return invalid(error);
    *count = 0;
    if ((!buffer && capacity) || capacity > PTRDIFF_MAX) return invalid(error);
    reply r = {0};
    int32_t s = end(tcb_conn_read(h, t, buffer, capacity, OUT(r)), &r, error);
    *count = (size_t)r.n;
    return s;
}

int32_t tc_conn_write(tc_handle h, tc_token t, void *buffer, size_t length, size_t *count, char **error) {
    if (!count) return invalid(error);
    *count = 0;
    if ((!buffer && length) || length > PTRDIFF_MAX) return invalid(error);
    reply r = {0};
    int32_t s = end(tcb_conn_write(h, t, buffer, length, OUT(r)), &r, error);
    *count = (size_t)r.n;
    return s;
}

int32_t tc_conn_close_write(tc_handle h, tc_token t, char **error) {
    reply r = {0};
    return end(tcb_conn_close_write(h, t, OUT(r)), &r, error);
}

int32_t tc_conn_readable(tc_handle h, int32_t *out, char **error) {
    if (!out) return invalid(error);
    *out = 0;
    reply r = {0};
    int32_t s = end(tcb_conn_readable(h, OUT(r)), &r, error);
    /* As the Go library: a handle that is no more counts as readable. */
    *out = s == TC_CLOSED || (s == TC_OK && r.n);
    return s;
}

int32_t tc_info(tc_handle h, tc_token t, char **out, char **error) {
    if (!out) return invalid(error);
    *out = NULL;
    reply r = {0};
    return string(tcb_info(h, t, OUT(r)), &r, out, error);
}

int32_t tc_client_ping(tc_handle h, tc_token t, int32_t *ms, char **error) {
    if (!ms) return invalid(error);
    *ms = 0;
    reply r = {0};
    int32_t s = end(tcb_client_ping(h, t, OUT(r)), &r, error);
    if (s == TC_OK) *ms = (int32_t)r.n;
    return s;
}

int32_t tc_client_disco_ping(tc_handle h, tc_token t, char **out, char **error) {
    if (!out) return invalid(error);
    *out = NULL;
    reply r = {0};
    return string(tcb_client_disco_ping(h, t, OUT(r)), &r, out, error);
}

int32_t tc_server_allow_client(tc_handle h, tc_token t, char *key, char **error) {
    reply r = {0};
    return end(tcb_server_allow_client(h, t, STR(key), OUT(r)), &r, error);
}

int32_t tc_drain(tc_handle h, tc_token t, char **error) {
    reply r = {0};
    return end(tcb_drain(h, t, OUT(r)), &r, error);
}

int32_t tc_address_parse(char *address, char **out, char **error) {
    if (!out) return invalid(error);
    *out = NULL;
    reply r = {0};
    return string(tcb_address_parse(STR(address), OUT(r)), &r, out, error);
}

int32_t tc_address_resolve(tc_token t, char *address, char *map_url, char **out, char **error) {
    (void)map_url;
    if (!out) return invalid(error);
    *out = NULL;
    reply r = {0};
    return string(tcb_address_resolve(t, STR(address), OUT(r)), &r, out, error);
}

int32_t tc_key_generate(char **out, char **error) {
    if (!out) return invalid(error);
    *out = NULL;
    reply r = {0};
    return string(tcb_key_generate(OUT(r)), &r, out, error);
}
