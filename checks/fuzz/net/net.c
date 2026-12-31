/* The fuzzer of the network packages: FZ=<target> ./net [libFuzzer's options] corpus/<target>. Blood alone; a trap, a promise
 * that does not hold, a hang or a memory fault stops it. */
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define ALL(X) X(dns) X(bonjour) X(derp) X(node) X(disco) X(wireguard) X(tcp) X(tcaddr) X(relaymap) X(fetch) X(cert) X(tls) X(frames) X(hello) X(proxy) X(dbus) X(relayurl) X(irohaddress) X(irohrelay) X(quicframes) X(quicpackets) X(quic) X(quicways) X(irohnode) X(irohpage)
#ifdef APP
#undef ALL
#define ALL(X) X(browser) X(places) X(slottext) X(message) X(backupid) X(scanned) X(notetext) X(wrist) X(helper) X(pieces) X(fileparts) X(addresses) X(kept)
#endif
#ifdef APP
/* The vault they share is made once, for its keys take their time. */
int32_t fz_wrist_made(uint8_t *, size_t); int32_t fz_wrist_run(const uint8_t *, size_t, const uint8_t *, size_t); int32_t fz_helper_run(const uint8_t *, size_t, const uint8_t *, size_t);
static uint8_t made[48 + 2 * 2017]; static int is_made;
static void make(void) { if (!is_made) { if (fz_wrist_made(made, sizeof made) != 1) { fprintf(stderr, "no vault: %.100s\n", (char *)made); exit(2); } is_made = 1; } }
int32_t fz_wrist(const uint8_t *d, size_t n) { make(); return fz_wrist_run(d, n, made, sizeof made); }
int32_t fz_helper(const uint8_t *d, size_t n) { make(); return fz_helper_run(d, n, made, sizeof made); }
#endif
#define DECLARE(n) int32_t fz_##n(const uint8_t *, size_t);
ALL(DECLARE)
#ifdef TWIN
/* `twin`: the same bytes to the original, in Go. The row says what a difference may be: 1, what Blood takes the original takes and reads the
 * same (Blood is the stricter one on purpose); 2, both take and refuse the same. */
#define PAIRS(X) X(tcaddr, 1) X(stun, 2) X(disco, 1) X(relaymap, 1) X(fetch, 1) X(proxy, 2) X(cert, 1)
#define DECLARE2(n, r) int64_t fz_twin_##n(const uint8_t *, size_t, uint8_t *, size_t); int64_t go_##n(uint8_t *, size_t, uint8_t *, size_t); \
    static int32_t pair_##n(const uint8_t *d, size_t l) { return pair(fz_twin_##n, go_##n, r, d, l); }
int64_t go_why(uint8_t *, size_t);
static int32_t pair(int64_t (*blood)(const uint8_t *, size_t, uint8_t *, size_t), int64_t (*go)(uint8_t *, size_t, uint8_t *, size_t), int rule, const uint8_t *d, size_t l) {
    static uint8_t a[1 << 20], b[1 << 20];
    int64_t x = blood(d, l, a, sizeof a), y = go((uint8_t *)d, l, b, sizeof b);
    int bad = x < 0 ? rule == 2 && y >= 0 : y == -3 ? 0 : y < 0 ? 1 : x != y || memcmp(a, b, x);
    if (bad && getenv("FZ_COLLECT")) {
        /* Each reason once, the first input for it beside it in that folder; what changes from input to input is taken out of its name. */
        static char seen[400][120]; static int all; char k[120]; int n = 0; static uint8_t w[2000]; int64_t wl = go_why(w, sizeof w);
        n += snprintf(k, 20, "%s-", x < 0 ? "stricter" : y < 0 ? "looser" : "other");
        for (int64_t i = 0; i < wl && n < 119; i++) { char c = w[i]; if (c == '"' || c == '\'' || c == '~' || c == ':') break; k[n++] = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ? c : '_'; }
        k[n] = 0;
        for (int i = 0; i < all; i++) if (!strcmp(seen[i], k)) return 1;
        if (all < 400) { strcpy(seen[all++], k); char f[600]; snprintf(f, sizeof f, "%s/%s", getenv("FZ_COLLECT"), k); FILE *o = fopen(f, "wb"); if (o) { fwrite(d, 1, l, o); fclose(o); } }
        return 1;
    }
    if (bad) { fprintf(stderr, "  blood (%lld): %.*s\n  go    (%lld): %.*s\n", (long long)x, (int)(x < 0 ? 0 : x > 500 ? 500 : x), a, (long long)y, (int)(y < 0 ? 0 : y > 500 ? 500 : y), b); y = go_why(b, sizeof b); fprintf(stderr, "  why: %.*s\n", (int)y, b); return 2; }
    return 1;
}
PAIRS(DECLARE2)
#undef ALL
#define ALL(X) PAIRS(ROW2)
#define ROW2(n, r) {#n, pair_##n},
#endif
#define ROW(n) {#n, fz_##n},
static const struct { const char *name; int32_t (*call)(const uint8_t *, size_t); } T[] = { ALL(ROW) };
int32_t blood_last_trap_code(void);
static int at = -1; static uint64_t draws;
/* The same draws for the same input. */
int getentropy(void *to, size_t n) { for (size_t i = 0; i < n; i++) { draws = draws * 6364136223846793005u + 1442695040888963407u; ((uint8_t *)to)[i] = draws >> 56; } return 0; }
int LLVMFuzzerInitialize(int *argc, char ***argv) {
    (void)argc; (void)argv; const char *want = getenv("FZ");
    for (unsigned i = 0; i < sizeof T / sizeof *T; i++) if (want && !strcmp(want, T[i].name)) at = i;
    if (at < 0) { fprintf(stderr, "FZ=<target>:\n"); for (unsigned i = 0; i < sizeof T / sizeof *T; i++) fprintf(stderr, "  %s\n", T[i].name); exit(2); }
    return 0;
}
int LLVMFuzzerTestOneInput(const uint8_t *d, size_t n) {
    draws = 1;
    /* A block of the input's own length, so that a read past it is seen. */
    uint8_t *own = malloc(n ? n : 1); memcpy(own, d, n);
    int32_t r = T[at].call(own, n); int trap = blood_last_trap_code();
    free(own);
    if (r != 1 || trap) { fprintf(stderr, "FINDING %s: %s %d\n", T[at].name, trap ? "trap" : "promise", trap ? trap : r); abort(); }
    return 0;
}
