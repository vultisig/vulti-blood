/*
 * The C side of the library: tailcat.h's functions as Go's libtailcat has them (cmd/libtailcat/main.go), over the
 * tcb_* functions of api.blood. Only what Blood's exports cannot do is here: NULL, malloc'd strings, and a thread's start.
 *
 * tcb_* answer a status and one more: 0 means that the call trapped.
 */
#include <pthread.h>
#include <stdatomic.h>
#include <stdlib.h>
#include <string.h>

#include "tailcat.h"
#include "tailcat_judge.h"
#include "tailcat_nearest.h"
#include <stdio.h>
#ifdef __APPLE__
#include <TargetConditionals.h>
#endif

typedef struct { uint64_t n, text; } reply; /* api.blood's `out` */
#define OUT(r) (uint64_t *)&(r), 2

extern uint64_t tcb_text(uint64_t h, uint8_t *into, size_t len);
extern void tcb_work(uint64_t h);
extern int32_t tcb_token_new(int64_t ns, uint64_t *out, size_t n);
extern int32_t tcb_token_cancel(uint64_t h, uint64_t *out, size_t n);
extern int32_t tcb_close(uint64_t h, uint64_t *out, size_t n);
extern int32_t tcb_client_new(const uint8_t *json, size_t len, uint64_t *out, size_t n);
extern int32_t tcb_server_new(const uint8_t *json, size_t len, uint64_t *out, size_t n);
extern int32_t tcb_server_start_nearest(const uint8_t *json, size_t len, const uint8_t *kept, size_t kept_len, uint64_t token, uint64_t *out, size_t n);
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

typedef struct { pthread_t id; } thread;

static void *run(void *t) {
#ifdef __APPLE__
    pthread_setname_np("tailcat");
#endif
    uint64_t h = *(uint64_t *)t;
    free(t);
    tcb_work(h);
    return NULL;
}

uint64_t tcb_thread_begin(uint64_t h) {
    thread *t = malloc(sizeof *t);
    uint64_t *at = malloc(sizeof *at); /* its own: the thread may outlive `t` (tcb_thread_leave) */
    if (!t || !at) { free(t); free(at); return 0; }
    *at = h;
    /* As much as Linux gives and Blood's own threads have; macOS would give 512 KiB. */
    pthread_attr_t a;
    pthread_attr_init(&a);
    pthread_attr_setstacksize(&a, 8 << 20);
    int bad = pthread_create(&t->id, &a, run, at);
    pthread_attr_destroy(&a);
    if (bad) { free(t); free(at); return 0; }
    return (uint64_t)(uintptr_t)t;
}

void tcb_thread_join(uint64_t at) {
    thread *t = (thread *)(uintptr_t)at;
    pthread_join(t->id, NULL);
    free(t);
}

void tcb_thread_leave(uint64_t at) {
    thread *t = (thread *)(uintptr_t)at;
    pthread_detach(t->id);
    free(t);
}

/* ---- the system's roots, kept (engine.blood) */

static _Atomic uint64_t kept;
static atomic_flag reading = ATOMIC_FLAG_INIT;

uint64_t tcb_roots(void) { return atomic_load(&kept); }
uint64_t tcb_roots_swap(uint64_t h) { return atomic_exchange(&kept, h); }
int32_t tcb_roots_reading(void) { return !atomic_flag_test_and_set(&reading); }
void tcb_roots_read(void) { atomic_flag_clear(&reading); }

/* A build for tests (build.sh --test-roots) trusts the file SSL_CERT_FILE names, so that a relay on this machine can be one's own. It
 * wants a symbol that only allow-test-roots.o has, so that an app links with it only if it is told to: a release by mistake does not. */
#ifdef TC_TEST_ROOTS
extern const int tailcat_built_for_tests_link_allow_test_roots_o_or_use_the_release_build;
int32_t tcb_roots_from_env(void) { return tailcat_built_for_tests_link_allow_test_roots_o_or_use_the_release_build; }
#define TESTS ",\"test_roots\":true"
#else
int32_t tcb_roots_from_env(void) { return 0; }
#define TESTS ""
#endif

/* ---- the system tells that the network has changed (engine.blood, Kept.hears): a descriptor in the low half, what else it takes to
 * end it in the high one; -1 if it does not tell, and then the network is looked at every 5 s. */
#if defined(__APPLE__)
#include <notify.h>
#include <poll.h>
#include <unistd.h>
/* configd's word for any change of addresses, routes or the primary network (kNotifySCNetworkChange). The pipe is macOS's, and waits. */
int64_t tcb_net_hears(void) {
    int fd = -1, token = 0;
    if (notify_register_file_descriptor("com.apple.system.config.network_change", &fd, 0, &token) != NOTIFY_STATUS_OK) return -1;
    return (int64_t)token << 32 | fd;
}
void tcb_net_hears_no_more(int64_t at) { notify_cancel((int)(at >> 32)); }
#elif defined(__linux__)
#include <linux/netlink.h>
#include <linux/rtnetlink.h>
#include <poll.h>
#include <sys/socket.h>
#include <unistd.h>
/* The groups Go listens to. Android lets no app do this since 11 (bind is refused): then -1. */
int64_t tcb_net_hears(void) {
    struct sockaddr_nl a = {.nl_family = AF_NETLINK, .nl_groups = RTMGRP_IPV4_IFADDR | RTMGRP_IPV6_IFADDR | RTMGRP_IPV4_ROUTE | RTMGRP_IPV6_ROUTE};
    int fd = socket(AF_NETLINK, SOCK_RAW | SOCK_CLOEXEC, NETLINK_ROUTE);
    if (fd < 0) return -1;
    if (bind(fd, (struct sockaddr *)&a, sizeof a)) { close(fd); return -1; }
    return fd;
}
void tcb_net_hears_no_more(int64_t at) { close((int)at); }
#else
int64_t tcb_net_hears(void) { return -1; }
void tcb_net_hears_no_more(int64_t at) { (void)at; }
#endif
#if defined(__APPLE__) || defined(__linux__)
int32_t tcb_net_heard(int64_t at) {
    struct pollfd p = {.fd = (int)(at & 0x7fffffff), .events = POLLIN};
    char b[4096];
    int any = 0;
    /* A read that fails for too much of it (ENOBUFS) is a word too. */
    for (int i = 0; i < 64 && poll(&p, 1, 0) > 0; i++) { any = 1; if (read(p.fd, b, sizeof b) == 0) break; }
    return any;
}
#else
int32_t tcb_net_heard(int64_t at) { (void)at; return 0; }
#endif

/* This machine's IPv6 addresses, 16 bytes each, by Go's rules (netmon.LocalAddresses): how many bytes. */
#if defined(__APPLE__) || defined(__linux__)
#include <ifaddrs.h>
#include <net/if.h>
#include <netinet/in.h>
uint64_t tcb_net_six(uint8_t *into, size_t room) {
    static const uint8_t tailscale[6] = {0xfd, 0x7a, 0x11, 0x5c, 0xa1, 0xe0};
    struct ifaddrs *all, *x;
    size_t n = 0;
    if (getifaddrs(&all)) return 0;
    for (x = all; x && n + 16 <= room; x = x->ifa_next) {
        if (!x->ifa_addr || x->ifa_addr->sa_family != AF_INET6 || !(x->ifa_flags & IFF_UP) || (x->ifa_flags & IFF_LOOPBACK)) continue;
        struct sockaddr_in6 s;
        memcpy(&s, x->ifa_addr, sizeof s);
        const struct in6_addr *a = &s.sin6_addr;
        if (IN6_IS_ADDR_LOOPBACK(a) || IN6_IS_ADDR_UNSPECIFIED(a) || IN6_IS_ADDR_LINKLOCAL(a) || IN6_IS_ADDR_V4MAPPED(a) || !memcmp(a, tailscale, 6)) continue;
        int same = 0;
        for (size_t i = 0; i < n; i += 16) same += !memcmp(into + i, a, 8);
        if (same < 2) { memcpy(into + n, a, 16); n += 16; }
    }
    freeifaddrs(all);
    return n;
}
#else
uint64_t tcb_net_six(uint8_t *into, size_t room) { (void)into; (void)room; return 0; }
#endif

void tcb_say(const uint8_t *what, size_t n) { fprintf(stderr, "tailcat: %.*s\n", (int)n, (const char *)what); }

/* ---- who judges a relay's certificates (tailcat_judge.h) */

/* iOS and its relatives, or a build that is to behave like them (the tests). */
#if (defined(__APPLE__) && TARGET_OS_IPHONE) || defined(TC_NO_SYSTEM_ROOTS)
#define NO_ROOTS 1
#else
#define NO_ROOTS 0
#endif

static _Atomic(tc_chain_judge) the_judge;
/* Judges that have not returned: a system that hangs must not cost a thread for every try. */
static atomic_int judging;
#define MOST_JUDGING 8

int32_t tc_set_chain_judge(tc_chain_judge judge) {
    atomic_store(&the_judge, judge);
    return TC_OK;
}

/* 0: the system's roots, by Blood. 1: the judge. 2: nobody, so refuse. */
int32_t tcb_judge_mode(void) { return atomic_load(&the_judge) ? 1 : NO_ROOTS ? 2 : 0; }

typedef struct {
    atomic_int refs, answer; /* answer: 0 none yet, 1 yes, 2 no */
    tc_chain_judge judge;
    size_t count;
    const uint8_t **certificates;
    size_t *lengths;
    uint8_t *bytes;
    char *host;
} question;

static void drop(question *q) {
    if (atomic_fetch_sub(&q->refs, 1) != 1) return;
    free(q->certificates); free(q->lengths); free(q->bytes); free(q->host); free(q);
}

static void *ask(void *at) {
    question *q = at;
    int32_t yes = q->judge(q->certificates, q->lengths, q->count, q->host);
    atomic_store(&q->answer, yes == 1 ? 1 : 2);
    atomic_fetch_sub(&judging, 1);
    drop(q);
    return NULL;
}

/* `chain`: each certificate with its length before it, 4 bytes big-endian. 0 if it cannot be asked. */
uint64_t tcb_judge_begin(const uint8_t *chain, size_t len, const uint8_t *host, size_t host_len) {
    size_t n = 0, at = 0, k = 0;
    for (; at < len; n++) {
        if (len - at < 4) return 0;
        size_t l = (size_t)chain[at] << 24 | (size_t)chain[at + 1] << 16 | (size_t)chain[at + 2] << 8 | chain[at + 3];
        if (l == 0 || l > len - at - 4) return 0;
        at += 4 + l;
    }
    if (!n || !host_len || memchr(host, 0, host_len)) return 0;
    question *q = calloc(1, sizeof *q);
    if (!q) return 0;
    atomic_init(&q->refs, 1);
    atomic_init(&q->answer, 0);
    q->judge = atomic_load(&the_judge);
    q->count = n;
    q->certificates = calloc(n, sizeof *q->certificates);
    q->lengths = calloc(n, sizeof *q->lengths);
    q->bytes = malloc(len);
    q->host = calloc(host_len + 1, 1);
    if (!q->judge || !q->certificates || !q->lengths || !q->bytes || !q->host) { drop(q); return 0; }
    memcpy(q->bytes, chain, len);
    memcpy(q->host, host, host_len);
    for (at = 0; k < n; k++) {
        q->lengths[k] = (size_t)chain[at] << 24 | (size_t)chain[at + 1] << 16 | (size_t)chain[at + 2] << 8 | chain[at + 3];
        q->certificates[k] = q->bytes + at + 4;
        at += 4 + q->lengths[k];
    }
    if (atomic_fetch_add(&judging, 1) >= MOST_JUDGING) { atomic_fetch_sub(&judging, 1); drop(q); return 0; }
    atomic_store(&q->refs, 2);
    pthread_t id;
    pthread_attr_t a;
    pthread_attr_init(&a);
    pthread_attr_setdetachstate(&a, PTHREAD_CREATE_DETACHED);
    pthread_attr_setstacksize(&a, 1 << 20);
    int bad = pthread_create(&id, &a, ask, q);
    pthread_attr_destroy(&a);
    if (bad) { atomic_fetch_sub(&judging, 1); drop(q); drop(q); return 0; }
    return (uint64_t)(uintptr_t)q;
}

int32_t tcb_judge_answer(uint64_t at) { return atomic_load(&((question *)(uintptr_t)at)->answer); }

/* Whatever it says later is heard by nobody. */
void tcb_judge_end(uint64_t at) { drop((question *)(uintptr_t)at); }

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

/* Only texts are given out, and keys and addresses are among them. */
void tc_free(void *p) {
    if (!p) return;
    memset(p, 0, strlen(p));
    __asm__ volatile("" : : "r"(p) : "memory");
    free(p);
}

int32_t tc_build_info(char **out, char **error) {
    if (!out) return invalid(error);
    if (error) *error = NULL;
    *out = copy("{\"abi_version\":1,\"go\":null" TESTS "}");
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

int32_t tc_server_start_nearest(char *config, const char *kept, tc_token t, tc_handle *out, char **choice, char **error) {
    if (out) *out = 0;
    if (choice) *choice = NULL;
    if (!out || !choice) return invalid(error);
    reply r = {0};
    int32_t s = string(tcb_server_start_nearest(STR(config), STR(kept), t, OUT(r)), &r, choice, error);
    if (s == TC_OK) *out = r.n; else if (r.n) tc_close(r.n, NULL);
    return s;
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
