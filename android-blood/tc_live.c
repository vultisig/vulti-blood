/* A tailcat server or client over tailcat.h alone, for either library: TEST KEYS ONLY, made on the spot, relay on loopback.
 *   tc_live server REGION.json ADDRESS_FILE     echoes; ends when stdin does
 *   tc_live client ADDRESS_FILE BYTES ...       sends and wants the same back, for each size on a connection of its own */
#include "tailcat.h"
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#define PORT 4711
static void need(const char *what, int32_t s, char *e) { if (s != TC_OK) { printf("FAILED %s: %d %s\n", what, s, e ? e : ""); exit(1); } }
static tc_token within(int s) { tc_token t; char *e = 0; need("token", tc_token_new((int64_t)s * 1000000000, &t, &e), e); return t; }
static char *slurp(const char *p) { static char b[1 << 16]; FILE *f = fopen(p, "r"); if (!f) { perror(p); exit(1); } b[fread(b, 1, sizeof b - 1, f)] = 0; fclose(f); return b; }
static int all(tc_handle c, tc_token t, uint8_t *b, size_t n) {
    for (size_t k = 0, m; k < n; k += m) { char *e = 0; m = 0; int32_t s = tc_conn_write(c, t, b + k, n - k, &m, &e); if (s != TC_OK) { printf("write: %d %s\n", s, e ? e : ""); return 0; } }
    return 1;
}
static void *echo(void *p) {
    tc_handle c = (tc_handle)(uintptr_t)p; uint8_t *b = malloc(65536); size_t n;
    while (n = 0, tc_conn_read(c, TC_NO_CANCEL, b, 65536, &n, 0) == TC_OK) if (!all(c, TC_NO_CANCEL, b, n)) break;
    tc_conn_close_write(c, TC_NO_CANCEL, 0); tc_close(c, 0); free(b); return 0;
}
static void *accepts(void *p) {
    tc_handle c; pthread_t t;
    while (tc_listener_accept((tc_handle)(uintptr_t)p, TC_NO_CANCEL, &c, 0) == TC_OK) { pthread_create(&t, 0, echo, (void *)(uintptr_t)c); pthread_detach(t); }
    return 0;
}
struct out { tc_handle c; tc_token t; uint8_t *b; size_t n; };
static void *sends(void *p) { struct out *o = p; all(o->c, o->t, o->b, o->n); tc_conn_close_write(o->c, o->t, 0); return 0; }
int main(int n, char **a) {
    static char j[1 << 17]; char *e = 0, *o = 0; tc_handle h, l; pthread_t t;
    setvbuf(stdout, 0, _IOLBF, 0);
    if (n == 4 && !strcmp(a[1], "server")) {
        snprintf(j, sizeof j, "{\"region\":%s}", slurp(a[2]));
        need("server_new", tc_server_new(j, &h, &e), e); need("start", tc_server_start(h, within(30), &e), e);
        need("listen", tc_server_listen(h, within(30), PORT, TC_TCP, &l, &e), e); need("info", tc_info(h, within(30), &o, &e), e);
        pthread_create(&t, 0, accepts, (void *)(uintptr_t)l);
        char *s = strstr(o, "\"address\":\""), *z = s ? strchr(s + 11, '"') : 0; if (!z) { puts("FAILED: no address"); return 1; }
        *z = 0; char x[4096]; snprintf(x, sizeof x, "%s.x", a[3]); FILE *f = fopen(x, "w"); fputs(s + 11, f); fclose(f); rename(x, a[3]);
        puts("server up"); while (read(0, x, 1) > 0) {} return 0;
    }
    if (n < 4) return 2;
    snprintf(j, sizeof j, "{\"address\":\"%s\"}", slurp(a[2])); need("client_new", tc_client_new(j, &h, &e), e);
    int32_t ms; need("ping", tc_client_ping(h, within(60), &ms, &e), e); printf("ok ping %d ms\n", ms);
    for (int i = 3; i < n; i++) {
        struct timespec t0, t1; size_t size = strtoul(a[i], 0, 0), k = 0, m; struct out s = {0, within(60), malloc(size), size}; uint8_t *got = malloc(size + 1); uint32_t r = i;
        for (size_t q = 0; q < size; q++) s.b[q] = (r = r * 1103515245 + 12345) >> 16;
        need("dial", tc_client_dial(h, s.t, PORT, TC_TCP, &s.c, &e), e); clock_gettime(CLOCK_MONOTONIC, &t0); pthread_create(&t, 0, sends, &s);
        int32_t st; while (m = 0, (st = tc_conn_read(s.c, s.t, got + k, size + 1 - k, &m, &e)) == TC_OK) k += m;
        pthread_join(t, 0); clock_gettime(CLOCK_MONOTONIC, &t1);
        if (st != TC_EOF || k + m != size || memcmp(got, s.b, size)) { printf("FAILED %zu bytes: status %d, %zu back %s\n", size, st, k + m, e ? e : ""); return 1; }
        printf("ok %zu bytes there and back, then the end, %.2f s\n", size, t1.tv_sec - t0.tv_sec + (t1.tv_nsec - t0.tv_nsec) / 1e9); tc_close(s.c, 0);
    }
    return 0;
}
