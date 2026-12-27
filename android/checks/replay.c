/* What twin.c recorded, played to one library alone, on any machine: the same arguments, random bytes and answers of the app's keys, and what it
 * says held against what the Rust said. TESTS ONLY.      replay LIBVULTI_FFI.so RECORD */
#include "twin.c"

static FILE *IN;
static uint32_t r4(void) { uint32_t v; if (fread(&v, 4, 1, IN) != 1) { puts("replay: the record is cut short"); exit(2); } return v; }
static uint64_t r8(void) { uint64_t v; if (fread(&v, 8, 1, IN) != 1) exit(2); return v; }
static Buf rb(void) { uint32_t n = r4(); Buf b = mine(n); if (n && fread(b.data, 1, n, IN) != n) exit(2); return b; }
static uint64_t *HAVE; static const char **KIND; static uint32_t ROOM; static long LOST;
static void set(uint32_t id, uint64_t h, uint16_t k) {
    if (id >= ROOM) { uint32_t n = id * 2 + 64; HAVE = realloc(HAVE, n * sizeof *HAVE); KIND = realloc(KIND, n * sizeof *KIND); memset(HAVE + ROOM, 0, (n - ROOM) * sizeof *HAVE); ROOM = n; }
    HAVE[id] = h; KIND[id] = OBJECT[k];
}
/* A new handle of an object for the call, which takes it; 0 when the library never made it. */
static uint64_t lent(uint32_t id) { return id < ROOM && HAVE[id] ? one(&B, "clone", KIND[id], HAVE[id]) : 0; }
/* Handles into a value, at the places the walk finds. */
static int insert(uint8_t **p, uint8_t *end, uint16_t type, const uint32_t *id, int *k) {
    const Wt *t = &WT[type];
    if (t->k == WOBJ) { uint64_t v = lent(id[(*k)++]); if (!v) return 0; v = __builtin_bswap64(v); memcpy(*p, &v, 8); *p += 8; return 1; }
    if (t->k == WOPT) { uint8_t is = *(*p)++; return !is || insert(p, end, t->a, id, k); }
    abort();      /* objects go in as they are or as one that may be missing */
}

int main(int n, char **v) {
    if (n != 3 || !(IN = fopen(v[2], "rb"))) return 2;
    setenv("TWIN_RUST", v[1], 1); setenv("TWIN_BLOOD", v[1], 1); ready();
    const Keys k = {own_free, own_clone, w_ecdh}; const Ids d = {own_free, own_clone, w_pub, w_sign, w_seed};
    uniffi_vulti_ffi_fn_init_callback_vtable_devicekeyprovider(&k); uniffi_vulti_ffi_fn_init_callback_vtable_identitykeyprovider(&d);
    static Own app; atomic_init(&app.refs, 1L << 40);
    long calls = 0, skipped = 0; uint32_t op;
    while (fread(&op, 4, 1, IN) == 1) {
        if (op == REC_FREE) { uint32_t id = r4(); if (id < ROOM && HAVE[id]) { one(&B, "free", KIND[id], HAVE[id]); HAVE[id] = 0; } continue; }
        int inside = (op & REC_INSIDE) != 0; Twin *t = ALL[op & ~REC_INSIDE]; Arg g[8]; Status st = {0}, none = {0}; Turn *turn = calloc(1, sizeof *turn); int here = 1; turn->t = t; NOW = turn;
        for (int i = 0; i < t->np; i++) switch (t->p[i].how) {
            case ANUM: g[i].x = r8(); if (t->rule == LIST_IN && i == 0) g[i].x = bloods_list(g[i].x); break;
            case AFOREIGN: g[i].x = (uint64_t)(uintptr_t)&app + 1; break;
            case AOBJ: g[i].x = lent(r4()); here &= g[i].x != 0; break;
            default: { Buf b = rb(); if (t->p[i].how == ABUF) { uint32_t m = r4(), ids_[64]; for (uint32_t j = 0; j < m; j++) ids_[j] = r4(); int at = 0; uint8_t *p = b.data; if (m) here &= insert(&p, p + b.len, t->p[i].type, ids_, &at); } g[i].b = theirs(&B, b.data, b.len); free(b.data); }
        }
        Buf random = rb(); turn->random.p = random.data; turn->random.n = random.len; turn->n = (int)r4();
        for (int i = 0; i < turn->n; i++) { turn->said[i].code = (int)r4(); Buf q = rb(), a = rb(); turn->said[i].ask = (Bytes){q.data, q.len, q.len, 0}; turn->said[i].answer = (Bytes){a.data, a.len, a.len, 0}; }
        Status want = {0}; Arg gave = {0}; uint32_t made = 0, inner[4096], ni = 0; want.code = (int8_t)r4();
        if (want.code) want.err = rb();
        else switch (t->gives.how) { case ANUM: gave.x = r8(); break; case AOBJ: made = r4(); break; case AVOID: break;
            default: gave.b = rb(); if (t->gives.how == ABUF) { ni = r4(); for (uint32_t j = 0; j < ni; j++) inner[j] = r4(); } }
        if (!here) { skipped++; LOST++; free(turn); NOW = 0; continue; }    /* a call on what an earlier one, told as wrong, did not make */
        turn->phase = BLOOD; Arg got = t->go(t->b, g, &st); turn->phase = APP; calls++; atomic_fetch_add(&t->calls, 1);
        if (st.code != want.code) { wrong(t, "another status", (size_t)want.code, (size_t)st.code); if (st.code == 2) printf("  %.*s\n", (int)st.err.len, (char *)st.err.data); }
        else if (st.code == 1 && (st.err.len != want.err.len || memcmp(st.err.data, want.err.data, st.err.len))) { if (want.err.data[3] == 1 && other_words(&st.err)) atomic_fetch_add(&WORDS, 1); else wrong(t, "another error", want.err.len, st.err.len); }
        if (turn->odd || (turn->at != turn->n && !want.code)) wrong(t, "the app's key asked otherwise", (size_t)turn->n, (size_t)turn->at);
        if (want.code) atomic_fetch_add(&t->refused, 1);
        if (!st.code && !want.code) {
            if (t->rule != REBUILD && t->rule != MORE_RANDOM && (turn->over || turn->random.at != turn->random.n)) wrong(t, "other random bytes taken", turn->random.n, turn->random.at);
            switch (t->gives.how) {
            case ANUM: if (got.x != gave.x && !(inside && t->rule == NOT_INSIDE)) wrong(t, "another number", gave.x, got.x); break;
            case AOBJ: set(made, got.x, t->gives.type); break;
            case ARAW: if (got.b.len != gave.b.len || memcmp(got.b.data, gave.b.data, got.b.len)) wrong(t, "another text", gave.b.len, got.b.len); B.free(got.b, &none); break;
            case ABUF: {
                Bytes x = {0}, y = {0}; Handles *h = calloc(1, sizeof *h); uint8_t *p = gave.b.data, *q = got.b.data;
                if (!walk(&p, p + gave.b.len, t->gives.type, &x, 0, 0)) abort();
                if (!walk(&q, got.b.data + got.b.len, t->gives.type, &y, h, 0) || q != got.b.data + got.b.len) wrong(t, "an answer that does not read", gave.b.len, got.b.len);
                else {
                    if (t->rule == LIST_OUT && x.n == y.n && x.n >= 8) { uint64_t u, w; memcpy(&u, x.p + x.n - 8, 8); memcpy(&w, y.p + y.n - 8, 8); x.n -= 8; y.n -= 8; if (!same_list(__builtin_bswap64(u), __builtin_bswap64(w))) wrong(t, "the list's number", 0, 0); }
                    if (x.n != y.n || (t->rule != OWN_ORDER && memcmp(x.p, y.p, x.n))) wrong(t, "another answer", x.n, y.n);
                    uint16_t kd[16]; int nk = kinds(t->gives.type, kd, 0);
                    for (uint32_t j = 0; j < ni && (int)j < h->n; j++) set(inner[j], h->at[j], kd[(int)j % nk]);
                }
                free(x.p); free(y.p); free(h); B.free(got.b, &none); break; }
            }
        }
        if (st.code) B.free(st.err, &none);
        for (int i = 0; i < turn->n; i++) { free(turn->said[i].ask.p); free(turn->said[i].answer.p); }
        free(turn->random.p); free(want.err.data); if (!want.code && (t->gives.how == ABUF || t->gives.how == ARAW)) free(gave.b.data);
        free(turn); NOW = 0;
    }
    printf("replay: %ld calls, %ld left out\n", calls, skipped); return 0;
}
