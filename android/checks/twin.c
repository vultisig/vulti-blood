#define _GNU_SOURCE
#include "twin.h"
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

/* ------------------------------------------------------- the two libraries */
typedef struct {
    Buf (*alloc)(uint64_t, Status *); void (*free)(Buf, Status *);
    void *lib;
} Core;
static Core R, B;
static pthread_once_t ONCE = PTHREAD_ONCE_INIT;
static void (*on_random)(int (*)(void *, size_t, int));
static int random_bytes(void *, size_t, int);
static void twin_took(const void *, size_t);
static void report(void);
static void *sym(Core *c, const char *n) { void *p = dlsym(c->lib, n); if (!p) { fprintf(stderr, "twin: no %s\n", n); abort(); } return p; }
static void opened(Core *c, const char *env) {
    const char *f = getenv(env); c->lib = f ? dlopen(f, RTLD_NOW | RTLD_LOCAL) : 0;
    if (!c->lib) { fprintf(stderr, "twin: %s: %s\n", env, f ? dlerror() : "not set"); abort(); }
    c->alloc = (Buf (*)(uint64_t, Status *))sym(c, "ffi_vulti_ffi_rustbuffer_alloc"); c->free = (void (*)(Buf, Status *))sym(c, "ffi_vulti_ffi_rustbuffer_free");
}
/* TWIN_RECORD: a file of the calls, what both were given and what the Rust answered, for replay.c. For a program that calls from one thread. */
static FILE *REC; static pthread_mutex_t REC_LOCK = PTHREAD_MUTEX_INITIALIZER;
static void once(void) {
    if (getenv("TWIN_RECORD") && !(REC = fopen(getenv("TWIN_RECORD"), "wb"))) abort();
    opened(&R, "TWIN_RUST"); opened(&B, "TWIN_BLOOD");
    for (int i = 0; i < ALL_N; i++) { ALL[i]->r = sym(&R, ALL[i]->name); ALL[i]->b = sym(&B, ALL[i]->name); }
    /* random.c, preloaded: both libraries' random bytes come by it. */
    on_random = (void (*)(int (*)(void *, size_t, int)))dlsym(RTLD_DEFAULT, "twin_on_random");
    if (!on_random) { fprintf(stderr, "twin: random.so is not preloaded\n"); abort(); }
    on_random(random_bytes); ((void (*)(void (*)(const void *, size_t)))dlsym(RTLD_DEFAULT, "twin_on_took"))(twin_took); atexit(report);
}
static void ready(void) { pthread_once(&ONCE, once); }

static Buf mine(uint64_t n) { Buf b = {n, n, calloc(n ? n : 1, 1)}; if (!b.data) abort(); return b; }
EXPORT Buf ffi_vulti_ffi_rustbuffer_alloc(uint64_t n, Status *st) { (void)st; return mine(n); }
EXPORT void ffi_vulti_ffi_rustbuffer_free(Buf b, Status *st) { (void)st; free(b.data); }
EXPORT Buf ffi_vulti_ffi_rustbuffer_from_bytes(Foreign f, Status *st) { (void)st; Buf b = mine((uint64_t)f.len); memcpy(b.data, f.data, (size_t)f.len); return b; }
EXPORT Buf ffi_vulti_ffi_rustbuffer_reserve(Buf b, uint64_t more, Status *st) { (void)st; Buf c = mine(b.len + more); memcpy(c.data, b.data, b.len); c.len = b.len; free(b.data); return c; }

/* ------------------------------------------- what is given to both the same */
typedef struct { uint8_t *p; size_t n, room, at; } Bytes;
static void put(Bytes *b, const void *p, size_t n) {
    if (b->n + n > b->room) { b->room = (b->n + n) * 2 + 64; b->p = realloc(b->p, b->room); if (!b->p) abort(); }
    if (n) memcpy(b->p + b->n, p, n);
    b->n += n;
}
typedef struct { int code; Bytes ask, answer; } Said;     /* one call of the app's object */
typedef struct Turn { struct Turn *out; const Twin *t; int phase; Bytes random; int draws, over; Said said[4096]; int n, at, odd; long app; } Turn;   /* app: nanoseconds spent in the app's own object */
static __thread Turn *NOW;
enum { APP, RUST, BLOOD };

static int random_bytes(void *p, size_t n, int seeds) {
    Turn *t = NOW;
    if (!t || t->phase == APP || seeds) return 0;          /* the system's */
    if (t->phase == RUST) return 2;                       /* the system's, and told to twin_took */
    t->draws++;
    if (t->t->rule == REBUILD) {                          /* its first half runs the rebuild with bytes that it throws away; see quick_calls.blood */
        if (t->draws == 1) { memset(p, 0x5a, n); return 1; }
        if (t->random.at == t->random.n) t->random.at = 0;      /* each run of it takes all of them, in pieces */
    }
    size_t k = t->random.n - t->random.at < n ? t->random.n - t->random.at : n;
    memcpy(p, t->random.p + t->random.at, k); t->random.at += k;
    if (k < n) { t->over++; for (size_t i = k; i < n; i++) ((uint8_t *)p)[i] = (uint8_t)(i * 37 + (size_t)t->over); }
    return 1;
}
static void twin_took(const void *p, size_t n) { if (NOW && NOW->phase == RUST) put(&NOW->random, p, n); }

/* --------------------------------------------------------- objects, in pairs */
typedef struct { atomic_long refs; uint64_t r, b; const char *kind; pthread_mutex_t lock; uint32_t id; uint16_t k; } Pair;
static void w4(uint32_t v) { fwrite(&v, 4, 1, REC); }
static void w8(uint64_t v) { fwrite(&v, 8, 1, REC); }
static void wb(const void *p, size_t n) { w4((uint32_t)n); fwrite(p, 1, n, REC); }
enum { REC_FREE = 0xffffffff, REC_INSIDE = 1u << 30 };
typedef struct { atomic_long refs; uint64_t app; int identity; } Own;            /* the app's: an odd handle, as UniFFI has them */
#define PAIR(h) ((Pair *)(uintptr_t)(h))
#define OWN(h) ((Own *)(uintptr_t)((h) - 1))
extern const char *const OBJECT[];
static uint64_t one(Core *c, const char *what, const char *kind, uint64_t h) {
    char n[96]; snprintf(n, sizeof n, "uniffi_vulti_ffi_fn_%s_%s", what, kind); Status s = {0};
    return ((uint64_t (*)(uint64_t, Status *))sym(c, n))(h, &s);
}
static uint64_t pair(uint64_t r, uint64_t b, uint16_t kind) {
    Pair *p = calloc(1, sizeof *p); atomic_init(&p->refs, 1); p->r = r; p->b = b; p->kind = OBJECT[kind]; p->k = kind; static atomic_uint IDS_; p->id = atomic_fetch_add(&IDS_, 1);
    pthread_mutexattr_t a; pthread_mutexattr_init(&a); pthread_mutexattr_settype(&a, PTHREAD_MUTEX_RECURSIVE); pthread_mutex_init(&p->lock, &a);
    return (uint64_t)(uintptr_t)p;
}
uint64_t twin_clone(uint64_t h) { atomic_fetch_add(&PAIR(h)->refs, 1); return h; }
void twin_free(uint64_t h) {
    Pair *p = PAIR(h); if (atomic_fetch_sub(&p->refs, 1) != 1) return;
    if (REC) { pthread_mutex_lock(&REC_LOCK); w4(REC_FREE); w4(p->id); pthread_mutex_unlock(&REC_LOCK); }
    one(&R, "free", p->kind, p->r); one(&B, "free", p->kind, p->b); free(p);
}

/* ------------------------------------------------- the app's two interfaces */
typedef struct { void (*free)(uint64_t); uint64_t (*clone)(uint64_t); void (*ecdh)(uint64_t, Buf, Buf *, Status *); } Keys;
typedef struct { void (*free)(uint64_t); uint64_t (*clone)(uint64_t); void (*pub)(uint64_t, Buf *, Status *); void (*sign)(uint64_t, Buf, Buf *, Status *); void (*seed)(uint64_t, Buf *, Status *); } Ids;
static Keys KEYS; static Ids IDS;
static atomic_long ASKED;
static Core *whose(void) { return NOW->phase == RUST ? &R : &B; }
static Buf theirs(Core *c, const void *p, size_t n) { Status s = {0}; Buf b = c->alloc(n, &s); memcpy(b.data, p, n); b.len = n; return b; }
static void own_free(uint64_t h) {
    Own *o = OWN(h); if (atomic_fetch_sub(&o->refs, 1) != 1) return;
    int phase = NOW ? NOW->phase : APP; if (NOW) NOW->phase = APP;
    (o->identity ? IDS.free : KEYS.free)(o->app); free(o); if (NOW) NOW->phase = phase;
}
static uint64_t own_clone(uint64_t h) { atomic_fetch_add(&OWN(h)->refs, 1); return h; }
/* Asked by the Rust: the app is, and what it said is kept. Asked by Blood: that is given again, if the question is the same. */
static void asked(uint64_t h, int what, const Buf *q, Buf *out, Status *st) {
    Turn *t = NOW; Core *c = whose(); Bytes ask = {0}; Status s = {0};
    put(&ask, &what, sizeof what); if (q) { put(&ask, q->data, q->len); c->free(*q, &s); }
    if (t->phase == RUST) {
        Said *d = &t->said[t->n++]; if (t->n > 4095) abort();
        Buf got = {0}, k = q ? mine(ask.n - sizeof what) : (Buf){0}; Status said = {0}; if (q) memcpy(k.data, ask.p + sizeof what, k.len);
        t->phase = APP; atomic_fetch_add(&ASKED, 1); struct timespec x, y; clock_gettime(CLOCK_MONOTONIC, &x);
        if (what == 0) KEYS.ecdh(OWN(h)->app, k, &got, &said); else if (what == 1) IDS.pub(OWN(h)->app, &got, &said); else if (what == 2) IDS.sign(OWN(h)->app, k, &got, &said); else IDS.seed(OWN(h)->app, &got, &said);
        clock_gettime(CLOCK_MONOTONIC, &y); t->app += (y.tv_sec - x.tv_sec) * 1000000000 + (y.tv_nsec - x.tv_nsec); t->phase = RUST; d->code = said.code; d->ask = ask;
        if (said.code) { put(&d->answer, said.err.data, said.err.len); free(said.err.data); } else { put(&d->answer, got.data, got.len); free(got.data); }
        st->code = said.code; *(said.code ? &st->err : out) = theirs(c, d->answer.p, d->answer.n); return;
    }
    Said *d = t->at < t->n ? &t->said[t->at++] : 0;
    if (!d || d->ask.n != ask.n || memcmp(d->ask.p, ask.p, ask.n)) { t->odd++; st->code = 2; st->err = theirs(c, "twin: asked otherwise", 21); }
    else { st->code = (int8_t)d->code; *(d->code ? &st->err : out) = theirs(c, d->answer.p, d->answer.n); }
    free(ask.p);
}
static void w_ecdh(uint64_t h, Buf q, Buf *o, Status *s) { asked(h, 0, &q, o, s); }
static void w_pub(uint64_t h, Buf *o, Status *s) { asked(h, 1, 0, o, s); }
static void w_sign(uint64_t h, Buf q, Buf *o, Status *s) { asked(h, 2, &q, o, s); }
static void w_seed(uint64_t h, Buf *o, Status *s) { asked(h, 3, 0, o, s); }
EXPORT void uniffi_vulti_ffi_fn_init_callback_vtable_devicekeyprovider(const Keys *k) {
    static const Keys w = {own_free, own_clone, w_ecdh}; ready(); KEYS = *k; const char *n = "uniffi_vulti_ffi_fn_init_callback_vtable_devicekeyprovider";
    ((void (*)(const Keys *))sym(&R, n))(&w); ((void (*)(const Keys *))sym(&B, n))(&w);
}
EXPORT void uniffi_vulti_ffi_fn_init_callback_vtable_identitykeyprovider(const Ids *k) {
    static const Ids w = {own_free, own_clone, w_pub, w_sign, w_seed}; ready(); IDS = *k; const char *n = "uniffi_vulti_ffi_fn_init_callback_vtable_identitykeyprovider";
    ((void (*)(const Ids *))sym(&R, n))(&w); ((void (*)(const Ids *))sym(&B, n))(&w);
}

/* --------------------------------------------------------- values, compared */
/* Goes through a value as UniFFI writes it: into `out` with maps in the order of their bytes (a hash map has none of its own) and handles as
 * zeros; handles into `h`. With `side`, the handles in `p` are pairs, and become the Rust's or Blood's. 0: not framed as its type. */
typedef struct { uint64_t at[4096]; int n; } Handles;
static int walk(uint8_t **p, uint8_t *end, uint16_t type, Bytes *out, Handles *h, int side) {
    const Wt *t = &WT[type]; uint32_t n; uint8_t *from = *p; static const uint8_t zero[8];
#define TAKE(k) do { if ((size_t)(end - *p) < (size_t)(k)) return 0; *p += (k); } while (0)
#define COUNT() do { TAKE(4); n = (uint32_t)from[0] << 24 | (uint32_t)from[1] << 16 | (uint32_t)from[2] << 8 | from[3]; if (out) put(out, from, 4); } while (0)
    switch (t->k) {
    case W1: TAKE(1); if (out) put(out, from, 1); return 1;
    case W4: TAKE(4); if (out) put(out, from, 4); return 1;
    case W8: TAKE(8); if (out) put(out, from, 8); return 1;
    case WTEXT: COUNT(); TAKE(n); if (out) put(out, from + 4, n); return 1;
    case WLIST: COUNT(); while (n--) if (!walk(p, end, t->a, out, h, side)) return 0; return 1;
    case WOPT: TAKE(1); if (*from > 1) return 0; if (out) put(out, from, 1); return *from ? walk(p, end, t->a, out, h, side) : 1;
    case WREC: for (int k = 0; k < t->b; k++) if (!walk(p, end, WF[t->a + k], out, h, side)) return 0; return 1;
    case WVAR: COUNT(); if (n < 1 || n > t->b) return 0; for (int k = 0; k < WC[t->a + n - 1].n; k++) if (!walk(p, end, WF[WC[t->a + n - 1].from + k], out, h, side)) return 0; return 1;
    case WOBJ: {
        TAKE(8); uint64_t v; memcpy(&v, from, 8); v = __builtin_bswap64(v);
        if (h) { if (h->n == 4096) abort(); h->at[h->n++] = v; }
        if (side) { v = one(side == RUST ? &R : &B, "clone", PAIR(v)->kind, side == RUST ? PAIR(v)->r : PAIR(v)->b); v = __builtin_bswap64(v); memcpy(from, &v, 8); }
        if (out) put(out, zero, 8); return 1; }
    case WMAP: {
        COUNT(); Bytes *all = calloc(n + 1u, sizeof *all); int ok = 1; uint32_t k = 0;
        for (; k < n && ok; k++) { Bytes e = {0}; ok = walk(p, end, t->a, &e, h, side) && walk(p, end, t->b, &e, h, side); uint32_t j = k; while (j > 0 && (e.n < all[j - 1].n || (e.n == all[j - 1].n && memcmp(e.p, all[j - 1].p, e.n) < 0))) { all[j] = all[j - 1]; j--; } all[j] = e; }
        for (uint32_t i = 0; i < k; i++) { if (out) put(out, all[i].p, all[i].n); free(all[i].p); }
        free(all); return ok; }
    }
    return 0;
}

static uint16_t twin_kind(const Twin *, int);
/* `VaultContents.list`, an answer's last eight bytes: a number each core counts for itself. The same for one has to be the same for the other. */
static struct { uint64_t r, b; } LISTS[1 << 16]; static int LISTS_N; static pthread_mutex_t LISTS_LOCK = PTHREAD_MUTEX_INITIALIZER;
static int same_list(uint64_t r, uint64_t b) {
    pthread_mutex_lock(&LISTS_LOCK); int ok = 1, seen = 0;
    for (int i = LISTS_N; i-- > 0 && !seen;) if (LISTS[i].r == r || LISTS[i].b == b) { seen = 1; ok = LISTS[i].r == r && LISTS[i].b == b; }
    if (!seen && LISTS_N < 1 << 16) { LISTS[LISTS_N].r = r; LISTS[LISTS_N++].b = b; }
    pthread_mutex_unlock(&LISTS_LOCK); return ok;
}
static uint64_t bloods_list(uint64_t r) {
    pthread_mutex_lock(&LISTS_LOCK); uint64_t b = r; for (int i = LISTS_N; i-- > 0;) if (LISTS[i].r == r) { b = LISTS[i].b; break; }
    pthread_mutex_unlock(&LISTS_LOCK); return b;
}
/* What Blood says of JSON that does not read, where the Rust has serde_json's words. */
static const char JSON[] = "the JSON does not read";
static atomic_long WORDS;
static int other_words(const Buf *b) { return b->len == 8 + sizeof JSON - 1 && b->data[3] == 1 && !memcmp(b->data + 8, JSON, sizeof JSON - 1); }

static pthread_mutex_t SAY = PTHREAD_MUTEX_INITIALIZER; static int SAID_N;
static void wrong(Twin *t, const char *what, size_t r, size_t b) {     /* never what was given or answered: lengths and places */
    atomic_fetch_add(&t->wrong, 1); pthread_mutex_lock(&SAY);
    if (SAID_N++ < 200) { const char *f = getenv("TWIN_OUT"); FILE *o = f ? fopen(f, "a") : stderr; if (o) { fprintf(o, "WRONG %s: %s, Rust %zu, Blood %zu\n", t->name, what, r, b); if (o != stderr) fclose(o); } }
    pthread_mutex_unlock(&SAY);
}

static Arg run(Core *c, int phase, Twin *t, const Arg *a, Status *st, Turn *turn) {
    Arg g[8];
    for (int i = 0; i < t->np; i++) switch (t->p[i].how) {
        case ANUM: g[i] = a[i]; if (t->rule == LIST_IN && i == 0 && phase == BLOOD) g[i].x = bloods_list(a[i].x); break;
        case AFOREIGN: g[i].x = a[i].x; break;
        case AOBJ: g[i].x = one(c, "clone", PAIR(a[i].x)->kind, phase == RUST ? PAIR(a[i].x)->r : PAIR(a[i].x)->b); break;
        default: g[i].b = theirs(c, a[i].b.data, a[i].b.len);
            if (t->p[i].how == ABUF) { uint8_t *p = g[i].b.data; if (!walk(&p, p + g[i].b.len, t->p[i].type, 0, 0, phase)) { fprintf(stderr, "twin: %s: argument %d\n", t->name, i); abort(); } }
    }
    struct timespec x, y; turn->app = 0; clock_gettime(CLOCK_MONOTONIC, &x); turn->phase = phase; Arg r = t->go(phase == RUST ? t->r : t->b, g, st); turn->phase = APP; clock_gettime(CLOCK_MONOTONIC, &y);
    atomic_fetch_add(phase == RUST ? &t->ns_r : &t->ns_b, (y.tv_sec - x.tv_sec) * 1000000000 + (y.tv_nsec - x.tv_nsec) - turn->app); return r;
}

/* The handles in a value, in their order, as the numbers of their pairs. */
static void ids(Buf b, uint16_t type) {
    Handles *h = calloc(1, sizeof *h); uint8_t *p = b.data; if (!walk(&p, p + b.len, type, 0, h, 0)) abort();
    w4((uint32_t)h->n); for (int i = 0; i < h->n; i++) w4(PAIR(h->at[i])->id);
    free(h);
}
static void record(Twin *t, const Arg *a, const Turn *turn, const Status *st, const Arg *back) {
    pthread_mutex_lock(&REC_LOCK); int i = 0; while (ALL[i] != t) i++;
    w4((uint32_t)i | (turn->out ? REC_INSIDE : 0));     /* INSIDE: made while the app's key was asked by another call, which comes later in the record */
    for (int k = 0; k < t->np; k++) switch (t->p[k].how) {
        case ANUM: w8(a[k].x); break; case AOBJ: w4(PAIR(a[k].x)->id); break; case AFOREIGN: break;
        default: wb(a[k].b.data, a[k].b.len); if (t->p[k].how == ABUF) ids(a[k].b, t->p[k].type); }
    wb(turn->random.p, turn->random.n); w4((uint32_t)turn->n);
    for (int k = 0; k < turn->n; k++) { w4((uint32_t)turn->said[k].code); wb(turn->said[k].ask.p, turn->said[k].ask.n); wb(turn->said[k].answer.p, turn->said[k].answer.n); }
    w4((uint32_t)st->code);
    if (st->code) wb(st->err.data, st->err.len);
    else switch (t->gives.how) { case ANUM: w8(back->x); break; case AOBJ: w4(PAIR(back->x)->id); break; case AVOID: break;
        default: wb(back->b.data, back->b.len); if (t->gives.how == ABUF) ids(back->b, t->gives.type); }
    pthread_mutex_unlock(&REC_LOCK);
}

Arg twin(Twin *t, Arg *a, Status *st) {
    ready(); Turn *turn = calloc(1, sizeof *turn); turn->out = NOW; turn->t = t; NOW = turn; atomic_fetch_add(&t->calls, 1);
    Pair *lock[8]; int nl = 0;
    for (int i = 0; i < t->np; i++) {
        if (t->p[i].how == AFOREIGN) { Own *o = calloc(1, sizeof *o); atomic_init(&o->refs, 2); o->app = a[i].x; o->identity = t->p[i].type; a[i].x = (uint64_t)(uintptr_t)o + 1; }
        if (t->p[i].how == AOBJ) { Pair *p = PAIR(a[i].x); int j = nl; while (j > 0 && lock[j - 1] > p) j--; if (j > 0 && lock[j - 1] == p) continue; memmove(lock + j + 1, lock + j, (size_t)(nl - j) * sizeof *lock); lock[j] = p; nl++; }
    }
    for (int i = 0; i < nl; i++) pthread_mutex_lock(&lock[i]->lock);
    Status rs = {0}, bs = {0}, s = {0}; Arg r = run(&R, RUST, t, a, &rs, turn), b = run(&B, BLOOD, t, a, &bs, turn), back; memset(&back, 0, sizeof back);
    if (rs.code != bs.code) {
        wrong(t, "another status", (size_t)rs.code, (size_t)bs.code);
        if (bs.code == 2 && getenv("TWIN_SAY")) fprintf(stderr, "twin: %.*s\n", (int)bs.err.len, (char *)bs.err.data);
    } else if (rs.code == 1 && (rs.err.len != bs.err.len || memcmp(rs.err.data, bs.err.data, rs.err.len))) {
        if (rs.err.len > 8 && rs.err.data[3] == 1 && other_words(&bs.err)) atomic_fetch_add(&WORDS, 1);
        else { wrong(t, "another error", rs.err.len, bs.err.len); if (getenv("TWIN_SAY")) for (int k = 0; k < 2; k++) { Buf e = k ? bs.err : rs.err; fprintf(stderr, "twin: %s: %s says %d ", t->name, k ? "Blood" : "Rust", e.data[3]); if (e.len > 8) fwrite(e.data + 8, 1, e.len - 8, stderr); fputc('\n', stderr); } }
    }
    if (turn->odd || (turn->at != turn->n && !rs.code)) wrong(t, "the app's key asked otherwise", (size_t)turn->n, (size_t)turn->at);
    if (!rs.code && !bs.code && t->rule != REBUILD && t->rule != MORE_RANDOM && (turn->over || turn->random.at != turn->random.n)) wrong(t, "other random bytes taken", turn->random.n, turn->random.at);
    if (rs.code) { atomic_fetch_add(&t->refused, 1); st->code = rs.code; st->err = mine(rs.err.len); memcpy(st->err.data, rs.err.data, rs.err.len); R.free(rs.err, &s); }
    else switch (t->gives.how) {
        case ANUM: back = r; if (!bs.code && r.x != b.x && !(t->rule == NOT_INSIDE && turn->out)) wrong(t, "another number", r.x, b.x); break;
        case AOBJ: if (bs.code) abort(); back.x = pair(r.x, b.x, t->gives.type); break;
        case ABUF: case ARAW:
            back.b = mine(r.b.len); memcpy(back.b.data, r.b.data, r.b.len);
            if (t->gives.how == ARAW) { if (!bs.code && (r.b.len != b.b.len || memcmp(r.b.data, b.b.data, r.b.len))) wrong(t, "another text", r.b.len, b.b.len); }
            else {
                Bytes x = {0}, y = {0}; Handles *h = calloc(2, sizeof *h); uint8_t *p = r.b.data, *q = b.b.data;
                if (!walk(&p, p + r.b.len, t->gives.type, &x, &h[0], 0)) abort();
                if (bs.code) { if (h[0].n) abort(); }
                else if (!walk(&q, b.b.data + b.b.len, t->gives.type, &y, &h[1], 0) || q != b.b.data + b.b.len) { wrong(t, "an answer that does not read", r.b.len, b.b.len); if (h[0].n) abort(); }
                else {
                    if (t->rule == LIST_OUT && x.n == y.n && x.n >= 8) {
                        uint64_t u, v; memcpy(&u, x.p + x.n - 8, 8); memcpy(&v, y.p + y.n - 8, 8); x.n -= 8; y.n -= 8;
                        if (!same_list(__builtin_bswap64(u), __builtin_bswap64(v))) wrong(t, "the list's number", 0, 0);
                    }
                    if (x.n != y.n) wrong(t, "a longer or shorter answer", x.n, y.n);
                    else if (t->rule != OWN_ORDER && memcmp(x.p, y.p, x.n)) { size_t k = 0; while (x.p[k] == y.p[k]) k++; wrong(t, "another answer, from byte", x.n, k); }
                    if (h[0].n) {     /* pairs in the place of the Rust's handles, which are found by what they are */
                        if (h[0].n != h[1].n) abort();
                        for (int i = 0; i < h[0].n; i++) { uint64_t was = __builtin_bswap64(h[0].at[i]); uint8_t *w = memmem(back.b.data, back.b.len, &was, 8); uint64_t v = __builtin_bswap64(pair(h[0].at[i], h[1].at[i], twin_kind(t, i))); if (!w) abort(); memcpy(w, &v, 8); }
                    }
                }
                free(x.p); free(y.p); free(h);
            }
            R.free(r.b, &s); if (!bs.code) B.free(b.b, &s); break;
    }
    if (bs.code) B.free(bs.err, &s);
    if (REC) record(t, a, turn, st, &back);
    for (int i = nl; i-- > 0;) pthread_mutex_unlock(&lock[i]->lock);
    for (int i = 0; i < t->np; i++) {
        if (t->p[i].how == AOBJ) twin_free(a[i].x);
        if (t->p[i].how == ABUF) { Handles *h = calloc(1, sizeof *h); uint8_t *p = a[i].b.data; walk(&p, p + a[i].b.len, t->p[i].type, 0, h, 0);
            for (int k = 0; k < h->n; k++) twin_free(h->at[k]);
            free(h); }
        if (t->p[i].how == ABUF || t->p[i].how == ARAW) free(a[i].b.data);
    }
    for (int i = 0; i < turn->n; i++) { free(turn->said[i].ask.p); free(turn->said[i].answer.p); }
    free(turn->random.p); NOW = turn->out; free(turn); return back;
}
/* The kinds of the objects in an answer, in their order: of a list or a record of them. */
static int kinds(uint16_t type, uint16_t *out, int n) {
    const Wt *t = &WT[type];
    if (t->k == WOBJ) { out[n++] = t->a; return n; }
    if (t->k == WREC) for (int k = 0; k < t->b; k++) n = kinds(WF[t->a + k], out, n);
    if (t->k == WLIST || t->k == WOPT) n = kinds(t->a, out, n);
    return n;
}
static uint16_t twin_kind(const Twin *t, int i) { uint16_t k[16]; int n = kinds(t->gives.type, k, 0); return k[n ? i % n : 0]; }

static void report(void) {
    if (REC) { pthread_mutex_lock(&REC_LOCK); fclose(REC); REC = 0; }
    const char *f = getenv("TWIN_OUT"); FILE *o = f ? fopen(f, "a") : stderr; if (!o) return;
    long calls = 0, bad = 0, no = 0; int used = 0;
    for (int i = 0; i < ALL_N; i++) {
        long c = atomic_load(&ALL[i]->calls), w = atomic_load(&ALL[i]->wrong), r = atomic_load(&ALL[i]->refused);
        if (c) { fprintf(o, "%s\t%ld\t%ld\t%ld\t%.1f\t%.1f\n", ALL[i]->name, c, r, w, (double)atomic_load(&ALL[i]->ns_r) / 1e3 / (double)c, (double)atomic_load(&ALL[i]->ns_b) / 1e3 / (double)c); used++; }
        calls += c; bad += w; no += r;
    }
    fprintf(o, "twin: %d of %d functions called, %ld calls, %ld of them refused by the Rust, the app's keys asked %ld times, %ld refusals of JSON in other words, %ld WRONG\n", used, ALL_N, calls, no, atomic_load(&ASKED), atomic_load(&WORDS), bad);
    if (o != stderr) fclose(o);
}
