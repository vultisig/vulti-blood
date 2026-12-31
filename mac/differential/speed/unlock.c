/* What an unlock with many logins takes in the core alone: the log read, the vault's key from two devices, and the first reconcile, which opens every login.
 *
 *   unlock make FILE LOGINS    a new vault of three made-up devices with made-up logins: TEST KEYS AND PASSWORDS ALONE, and they lie in FILE as they are
 *   unlock open FILE ROUNDS    the median of ROUNDS, in ms. BLOOD_THREADS=N: with so many threads
 *
 *   unlock parts FILE          opened in parts, the vault is the same as at once: unlock-parts.sh
 *
 * unlock.sh runs it, here or on a phone. */
#include "vb_mac.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#define NOW 1800000000u
int vulti_blood_thread_enter(void);
typedef struct { uint8_t *p; size_t n, room; } Buf;
static uint8_t *out; static size_t room = 1 << 20;
static void stop(const char *what, int n) { printf("unlock: %s: %d\n", what, n); exit(1); }
static void add(Buf *b, const void *p, size_t n) {
    if (b->n + n > b->room) { b->room = 2 * (b->n + n); b->p = realloc(b->p, b->room); if (!b->p) stop("no memory", 0); }
    memcpy(b->p + b->n, p, n); b->n += n;
}
static void add32(Buf *b, uint32_t v) { add(b, &v, 4); }
static uint64_t object(const char *what, int32_t n) { uint64_t h; if (n < 9 || out[0]) stop(what, n); memcpy(&h, out + 1, 8); return h; }
/* An answer of bytes: u8 0, then the bytes with their length, which stay so. */
static void bytes(const char *what, int32_t n, Buf *to) { if (n < 5 || out[0]) stop(what, n); add(to, out + 1, n - 1); }
static void end(uint64_t h) { uint8_t one[16]; if (vb_mac_object_end(h, one, sizeof one) != 1) stop("end", 0); }
static double ms(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1e3 + t.tv_nsec / 1e6; }
static int by(const void *a, const void *b) { double x = *(const double *)a - *(const double *)b; return x < 0 ? -1 : x > 0; }
static double median(double *v, int n) { qsort(v, n, sizeof *v, by); return v[n / 2]; }

static int make(const char *name, int logins) {
    uint64_t s[4], key[4]; Buf deals = {0}, mine[4] = {{0}};
    add32(&deals, 3); for (int m = 1; m < 4; m++) add32(&mine[m], 3);
    for (int i = 1; i < 4; i++) s[i] = object("setup", vb_mac_setup_session_new(i, (const uint8_t *)"speed", 5, out, room));
    for (int i = 1; i < 4; i++) {
        bytes("dealing", vb_mac_setup_session_dealing(s[i], out, room), &deals);
        for (int m = 1; m < 4; m++) { uint8_t from = i; add(&mine[m], &from, 1); bytes("share", vb_mac_setup_session_share_for(s[i], m, out, room), &mine[m]); }
    }
    for (int i = 1; i < 4; i++) key[i] = object("finalize", vb_mac_setup_session_finalize(s[i], deals.p, deals.n, mine[i].p, mine[i].n, out, room));
    uint64_t v = object("vault", vb_mac_create_vault_unlocked(key[1], out, room)), u; memcpy(&u, out + 9, 8);
    Buf f = {0}, ask = {0}; bytes("vault bytes", vb_mac_vault_to_bytes(v, out, room), &f); bytes("public shares", vb_mac_key_share_public_shares(key[1], out, room), &f);
    bytes("challenge", vb_mac_vault_unlock_challenge(v, out, room), &ask);
    for (int i = 1; i < 3; i++) bytes("partial", vb_mac_key_share_partial_unlock(key[i], ask.p + 4, ask.n - 4, out, room), &f);
    uint64_t log = object("log", vb_mac_vault_log_new(out, room)); uint8_t *entry = malloc(room), none = 0, one[16];
    for (int i = 0; i < logins; i++) {
        char site[64], user[64], pass[32], note[128];
        int a = snprintf(site, sizeof site, "shop-%d.example", i), b = snprintf(user, sizeof user, "ada.%d@mail.example", i % 7), c = snprintf(pass, sizeof pass, "Test-1!word%d", i);
        int d = i % 5 ? 0 : snprintf(note, sizeof note, "A made-up note of a login that nobody has, number %d.", i);
        int32_t n = vb_mac_new_login((uint8_t *)site, a, (uint8_t *)user, b, (uint8_t *)pass, c, (uint8_t *)note, d, 1, &none, 1, (uint8_t *)"", 0, NOW - 1000 - i, entry, room);
        if (n < 40) stop("login", n);
        n = vb_mac_unlocked_vault_seal_entry(u, v, entry, n, out, room); if (n < 5 || out[0]) stop("seal", n);
        if (vb_mac_vault_log_add(log, out + 5, n - 5, one, sizeof one) != 1) stop("add", 0);
    }
    room = (size_t)logins * 8192 + (1 << 20); out = realloc(out, room); if (!out) stop("no memory", 0);
    bytes("log bytes", vb_mac_vault_log_to_bytes(log, out, room), &f);
    FILE *o = fopen(name, "wb"); if (!o || fwrite(f.p, 1, f.n, o) != f.n || fclose(o)) stop("write", 0);
    return 0;
}

/* What `make` wrote. */
typedef struct { uint8_t *p[5]; uint32_t n[5]; Buf two; } Kept;
static Kept read_(const char *name) {
    FILE *f = fopen(name, "rb"); Kept k = {0}; if (!f) stop("open", 0);
    fseek(f, 0, SEEK_END); size_t size = ftell(f), at = 0; rewind(f); uint8_t *b = malloc(size);
    if (!b || fread(b, 1, size, f) != size) stop("read", 0);
    fclose(f);
    for (int i = 0; i < 5; i++) { if (at + 4 > size) stop("file", i); memcpy(&k.n[i], b + at, 4); k.p[i] = b + at + 4; at += 4 + (size_t)k.n[i]; }
    if (at != size) stop("file", 5);
    add32(&k.two, 2); for (int i = 2; i < 4; i++) { add32(&k.two, k.n[i]); add(&k.two, k.p[i], k.n[i]); }
    return k;
}
static uint64_t vault_(Kept k) { return object("vault", vb_mac_vault_from_bytes(k.p[0], k.n[0], out, room)); }
static uint64_t log_(Kept k) { return object("log", vb_mac_vault_log_from_bytes(k.p[4], k.n[4], out, room)); }
static uint64_t session(Kept k, uint64_t v) { return object("unlock", vb_mac_vault_unlock(v, k.p[1], k.n[1], k.two.p, k.two.n, out, room)); }
static uint64_t count(uint64_t l) { uint64_t n; if (vb_mac_vault_log_count(l, out, room) != 8) stop("count", 0); memcpy(&n, out, 8); return n; }

#ifdef PARTS   /* a library that has the call */
static int wrong;
static void not(int is, const char *what, long part, long bad, long got) { if (is) { printf("WRONG %s, parts of %ld, %ld that do not open: %ld\n", what, part, bad, got); wrong++; } }
/* Records that do not open: one cut short, the others no record at all. */
static void spoil(uint64_t l, long bad) {
    uint8_t one[16], b[1300]; memset(b, 'x', sizeof b); b[0] = 3;
    for (long i = 0; i < bad; i++) { b[9] = i; if (vb_mac_vault_log_add(l, b, i ? sizeof b : 40, one, 16) != 1) stop("add", 0); }
}
static int parts(const char *name) {
    Kept k = read_(name); uint64_t v = vault_(k), l = log_(k), logins = count(l), u; end(l);
    size_t need = 65536 + 768 * (size_t)(logins + 20); uint8_t *whole = calloc(1, need), *now = calloc(1, need);
    static const long bads[] = {0, 2, 20}, sizes[] = {3, 7, 64, 1000, 1025, 1000000};
    for (int j = 0; j < 3; j++) {
        /* A reconcile changes the log: each has its own. */
        long bad = bads[j]; l = log_(k); spoil(l, bad); u = session(k, v);
        int32_t n = vb_mac_unlocked_vault_reconcile(u, v, l, NOW, whole, need), m; if (n < 9 || whole[0]) stop("reconcile", n);
        end(u); end(l);
        for (int i = 0; i < (int)(sizeof sizes / sizeof *sizes); i++) {
            long part = sizes[i], calls = 0, all = logins + bad, most = 3 * all / part + 4;
            l = log_(k); spoil(l, bad); u = session(k, v);
            do { m = vb_mac_unlocked_vault_open_some(u, l, part, out, 1); calls++; if (m != 1 || out[0] > 1) stop("open some", m); } while (out[0] && calls <= most);
            /* Nothing is refused: just as many as it takes, so none has more or fewer than were asked for. */
            if (!bad) not(calls != (all + part - 1) / part, "another number of parts", part, bad, calls);
            not(calls > most, "no end", part, bad, calls);
            m = vb_mac_unlocked_vault_reconcile(u, v, l, NOW, now, need);
            not(m != n || memcmp(whole, now, n - 8), "another answer", part, bad, m);   /* the last 8 are the list's number */
            not(vb_mac_unlocked_vault_open_some(u, l, part, out, 1) != 1 || out[0], "more after all", part, bad, out[0]);
            end(u); end(l);
        }
    }
    l = log_(k); u = session(k, v); not(vb_mac_unlocked_vault_open_some(u, l, 9, out, 0) != -2, "too little room", 9, 0, 0); end(u);
    not(vb_mac_unlocked_vault_open_some(u, l, 9, out, 8) != -3, "a session that was ended", 9, 0, 0);
    u = session(k, v); not(vb_mac_unlocked_vault_open_some(u, 0, 9, out, 8) != -3, "no log", 9, 0, 0); end(u);
    end(l); end(v); printf("%llu logins in parts: %d wrong\n", (unsigned long long)logins, wrong); return wrong != 0;
}
#endif

static int open_(const char *name, int rounds) {
    if (rounds < 1 || rounds > 99) stop("rounds", rounds);
    Kept k = read_(name);
    double all[4][99]; uint64_t logins = 0;
    for (int r = 0; r < rounds; r++) {
        double a = ms();
        uint64_t v = vault_(k), l = log_(k);
        double c = ms();
        uint64_t u = session(k, v);
        double d = ms();
        logins = count(l);
        /* As the app asks: the most an answer can take, by the log's size, zeroed. */
        size_t need = 65536 + 768 * (size_t)logins; uint8_t *to = calloc(1, need); int32_t got = vb_mac_unlocked_vault_reconcile(u, v, l, NOW, to, need);
        double e = ms();
        if (got < 9 || to[0]) stop("reconcile", got);
        uint32_t entries; memcpy(&entries, to + 1, 4); if (entries != logins) stop("not all are there", entries);
        got = vb_mac_unlocked_vault_reconcile(u, v, l, NOW, to, need); if (got < 9 || to[0]) stop("again", got);
        all[0][r] = c - a; all[1][r] = d - c; all[2][r] = e - d; all[3][r] = ms() - e;
        memset(to, 0, need); free(to); end(u); end(l); end(v);
    }
    double first = median(all[2], rounds), again = median(all[3], rounds);
    printf("%6llu logins: all %7.0f ms = log %4.0f + key %3.0f + first reconcile %7.0f (of it the opening about %.0f); a reconcile again %.0f\n",
        (unsigned long long)logins, median(all[0], rounds) + median(all[1], rounds) + first, median(all[0], rounds), median(all[1], rounds), first, first - again, again);
    return 0;
}

int main(int c, char **v) {
    if (c < 3 || !(out = calloc(1, room)) || vulti_blood_thread_enter() < 0) return 2;
#ifdef PARTS
    if (!strcmp(v[1], "parts")) return parts(v[2]);
#endif
    if (c != 4) return 2;
    return !strcmp(v[1], "make") ? make(v[2], atoi(v[3])) : !strcmp(v[1], "open") ? open_(v[2], atoi(v[3])) : 2;
}
