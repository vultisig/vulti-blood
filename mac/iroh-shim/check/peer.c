/* One of two devices, through the C interface of vulti_net.h alone, as apple/Shared/Core/Iroh.swift uses it:
 *   peer host|guest FOLDER relay|any
 * It prints what every call answered: no keys but the public half of the fixed test key, no times. peer.rs does the same calls on
 * vulti-net's Rust functions; the two must print the same (same.py). VN_TEST_RELAY is the relay of the test copy. */
#include "vulti_net.h"
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

static const char *dir;
static bool only;
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }
static const char *yes(bool b) { return b ? "yes" : "no"; }
static uint8_t at(size_t i) { return (uint8_t)(i * 31 + (i >> 8) * 7 + (i >> 16) + 5); }

static char *address(vn_node *n, uint32_t wait) {
    char *a = vn_node_address(n, wait), *mine = a ? strdup(a) : NULL;
    if (a) vn_string_free(a);
    return mine;
}
static void leave(const char *name, const char *text) {
    char p[512], q[520]; snprintf(p, sizeof p, "%s/%s", dir, name); snprintf(q, sizeof q, "%s.new", p);
    FILE *f = fopen(q, "w"); fputs(text, f); fclose(f); rename(q, p);
}
static char *find(const char *name) {
    static char b[1024]; char p[512]; snprintf(p, sizeof p, "%s/%s", dir, name);
    for (int i = 0; i < 3000; i++) {
        FILE *f = fopen(p, "r");
        if (f) { size_t n = fread(b, 1, sizeof b - 1, f); b[n] = 0; fclose(f); return b; }
        usleep(10000);
    }
    printf("nothing in %s\n", name); exit(1);
}
static vn_conn *dial(const char *what, vn_node *n, const char *a, uint8_t kind, uint32_t wait, vn_cancel_token *c) {
    vn_conn *conn = vn_node_dial(n, a, kind, wait, c);
    char *e = vn_last_error();
    printf("dial, %s: %s [%s]\n", what, yes(conn), e); vn_string_free(e);
    return conn;
}
static vn_conn *accept_(const char *what, vn_node *n, uint8_t kind, uint32_t wait) {
    vn_conn *c = vn_node_accept(n, kind, wait); printf("accept, %s: %s\n", what, yes(c)); return c;
}
static void say(const char *what, vn_conn *c, size_t n) {
    uint8_t *b = malloc(n + 1); for (size_t i = 0; i < n; i++) b[i] = at(i);
    printf("write, %s, %zu: %s\n", what, n, yes(vn_conn_write(c, b, n))); free(b);
}
/* Reads n bytes, or to the end when n is 0. */
static void hear(const char *what, vn_conn *c, size_t n) {
    static uint8_t b[65536]; size_t got = 0; bool right = true; ssize_t r = 1;
    while ((!n || got < n) && (r = vn_conn_read(c, b, n && n - got < sizeof b ? n - got : sizeof b, 20000)) > 0) {
        for (ssize_t i = 0; i < r; i++) right &= b[i] == at(got + i);
        got += r;
    }
    printf("read, %s: %zu bytes, right %s, last %zd\n", what, got, yes(right), r > 0 ? 1 : r);
}
static void once(const char *what, vn_conn *c, uint32_t wait) {
    uint8_t b[16]; printf("read, %s: %zd\n", what, vn_conn_read(c, b, sizeof b, wait));
}
static void way(vn_conn *c) {
    bool d = false; for (int i = 0; i < 100 && !(d = vn_conn_is_direct(c)) ; i++) usleep(only ? 20000 : 100000);
    printf("direct: %s\n", yes(d));
}
static void *cancels(void *p) { usleep(300000); vn_cancel(p); return NULL; }
static void *closes(void *p) { usleep(300000); vn_conn_close(p); return NULL; }
static void *ends(void *p) { usleep(300000); vn_node_close(p); return NULL; }

static vn_node *start(void) {
    uint8_t k[32], l[32]; vn_key_generate(k); vn_key_generate(l);
    printf("two new keys differ: %s\n", yes(memcmp(k, l, 32)));
    vn_node *n = vn_node_start(k, only); char *e = vn_last_error();
    printf("start: %s [%s], closed %s\n", yes(n), e, yes(!n || vn_node_is_closed(n))); vn_string_free(e);
    if (!n) exit(1);
    return n;
}
static void finish(vn_node *n) {
    pthread_t t; double s = now(); pthread_create(&t, NULL, ends, n);
    accept_("until the node is closed", n, VN_KIND_QR, 15000); pthread_join(t, NULL);
    printf("at once: %s, closed %s\n", yes(now() - s < 8), yes(vn_node_is_closed(n)));
    vn_node_free(n);
}

static void host(void) {
    uint8_t fixed[32]; memset(fixed, 1, 32); vn_node *f = vn_node_start(fixed, only); char *a = address(f, 20000);
    printf("the test key's address: %.66s, then the relay %s\n", a ? a : "none", yes(a && !strncmp(a + 66, ",", 1) && !strcmp(a + 67, getenv("VN_TEST_RELAY"))));
    free(a); vn_node_free(f);
    vn_node *n = start();
    a = address(n, 20000); printf("address: %zu characters\n", a ? strlen(a) : 0); if (!a) exit(1);
    char *b = address(n, 0); printf("again, without waiting: the same %s\n", yes(b && !strcmp(a, b))); free(b);
    accept_("nobody there", n, VN_KIND_QR, 200); printf("closed: %s\n", yes(vn_node_is_closed(n)));
    leave("address", a); free(a);
    vn_conn *s = accept_("sync", n, VN_KIND_SYNC, 20000); say("the host first", s, 5); hear("answer", s, 3);
    accept_("a sync is no QR", n, VN_KIND_QR, 200); leave("no-qr", "");
    vn_conn *q = accept_("QR", n, VN_KIND_QR, 20000);
    size_t sizes[] = {1, 200, 65536, 3000000};
    for (int i = 0; i < 4; i++) { hear("QR", q, sizes[i]); say("QR", q, sizes[i]); }
    hear("to the end", q, 0); once("after the end", q, 0); way(q);
    say("after the guest's end", q, 500000); vn_conn_close_write(q); vn_conn_close(q); vn_conn_free(q);
    once("the guest closed", s, 20000); vn_conn_free(s);
    find("many");
    vn_conn *m[40]; int k = 0; while (k < 40 && (m[k] = vn_node_accept(n, VN_KIND_QR, 700))) k++;
    printf("waiting for nobody: %d kept\n", k); while (k) vn_conn_free(m[--k]);
    s = accept_("after a network change", n, VN_KIND_SYNC, 20000); vn_node_network_changed(n); say("after it", s, 1000); hear("the last", s, 1); 
    leave("done", ""); find("bye"); vn_conn_free(s); finish(n);
}
static void guest(void) {
    vn_node *n = start();
    char *a = strdup(find("address")), t[200]; pthread_t th;
    dial("empty", n, "", 0, 1000, NULL); dial("tailcat's", n, "tcAAAA", 0, 1000, NULL); dial("no relay", n, "vnabcd", 0, 1000, NULL);
    dial("a key too short", n, "vnabcd,http://127.0.0.1:1/", 0, 1000, NULL);
    snprintf(t, sizeof t, "%.66s,not a url", a); dial("a relay that is none", n, t, 0, 1000, NULL);
    dial("not text", n, "vn\xff\xfe,", 0, 1000, NULL);
    snprintf(t, sizeof t, "vn8a88e3dd7409f195fd52db2d3cba5d72ca6709bf1d94121bf3748801b40f6f5c%s", a + 66);
    dial("nobody has this key", n, t, 0, 1200, NULL);
    vn_cancel_token *c = vn_cancel_new(); vn_cancel(c); dial("cancelled before", n, a, 0, 15000, c); vn_cancel_free(c);
    c = vn_cancel_new(); double s0 = now(); pthread_create(&th, NULL, cancels, c); dial("cancelled meanwhile", n, t, 0, 15000, c);
    pthread_join(th, NULL); vn_cancel_free(c); printf("at once: %s\n", yes(now() - s0 < 5));
    c = vn_cancel_new(); vn_conn *s = dial("sync", n, a, VN_KIND_SYNC, 20000, c); vn_cancel_free(c); if (!s) exit(1);
    hear("the host's first", s, 5); say("answer", s, 3); once("nothing comes", s, 200);
    find("no-qr"); vn_conn *q = dial("QR", n, a, VN_KIND_QR, 20000, NULL); if (!q) exit(1);
    size_t sizes[] = {1, 200, 65536, 3000000};
    for (int i = 0; i < 4; i++) { say("QR", q, sizes[i]); hear("QR", q, sizes[i]); }
    way(q); vn_conn_close_write(q); say("after my end", q, 1); hear("to the end", q, 0); vn_conn_free(q);
    pthread_create(&th, NULL, closes, s); once("closed here meanwhile", s, 0); pthread_join(th, NULL); say("after the close", s, 1); vn_conn_free(s);
    vn_conn *m[20]; int k = 0; for (int i = 0; i < 20; i++) k += (m[i] = vn_node_dial(n, a, VN_KIND_QR, 20000, NULL)) != NULL;
    printf("twenty dials: %d\n", k); usleep(500000); leave("many", ""); 
    vn_node_network_changed(n);
    s = dial("after a network change", n, a, VN_KIND_SYNC, 20000, NULL); if (!s) exit(1); hear("after it", s, 1000); say("the last", s, 1);
    for (int i = 0; i < 20; i++) if (m[i]) vn_conn_free(m[i]);
    find("done"); vn_conn_free(s); leave("bye", "");
    vn_node_close(n); vn_conn *d = vn_node_dial(n, a, 0, 3000, NULL); printf("dial, a closed node: %s\n", yes(d)); free(a); vn_node_free(n);
}
int main(int n, char **v) {
    if (n != 4) return 2;
    setvbuf(stdout, NULL, _IOLBF, 0); dir = v[2]; only = !strcmp(v[3], "relay");
    if (!strcmp(v[1], "host")) host(); else guest();
    puts("end"); return 0;
}
