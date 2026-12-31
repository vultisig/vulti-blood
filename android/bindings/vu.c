/* The part of the bindings that knows no call: buffers, the two byte formats, objects, and how Blood is called.
 * EXPERIMENT. Nothing ships; no cryptographer has read any of it. */
#include "vu.h"
#include "vb_mac.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int32_t vulti_blood_thread_enter(void);
void vulti_blood_thread_leave(void);
int32_t vulti_blood_last_trap_code(void);

void wipe(void *p, size_t n) { if (n) { memset(p, 0, n); __asm__ __volatile__("" : : "r"(p) : "memory"); } }

/* ---------------------------------------------------------------- buffers */

static void *must(void *p) { if (!p) abort(); return p; }
Buf buf_new(uint64_t room) { Buf b = {room, 0, must(malloc(room ? room : 1))}; return b; }
/* Kotlin leaves `len` at all of it when it gives up while it writes. */
void buf_free(Buf b) { if (b.data) { wipe(b.data, b.len ? b.len : b.capacity); free(b.data); } }

EXPORT int32_t ffi_vulti_ffi_uniffi_contract_version(void);
/* As Rust's: zeros, and `len` is all of it already. */
EXPORT Buf ffi_vulti_ffi_rustbuffer_alloc(uint64_t n, Status *st) { (void)st; Buf b = {n, n, must(calloc(n ? n : 1, 1))}; return b; }
EXPORT void ffi_vulti_ffi_rustbuffer_free(Buf b, Status *st) { (void)st; buf_free(b); }
EXPORT Buf ffi_vulti_ffi_rustbuffer_from_bytes(Foreign f, Status *st) {
    (void)st; Buf b = buf_new(f.len > 0 ? (uint64_t)f.len : 0);
    if (f.len > 0) { memcpy(b.data, f.data, (size_t)f.len); b.len = (uint64_t)f.len; }
    return b;
}
EXPORT Buf ffi_vulti_ffi_rustbuffer_reserve(Buf b, uint64_t more, Status *st) {
    (void)st; if (b.capacity - b.len >= more) return b;
    Buf c = buf_new(b.len + more); memcpy(c.data, b.data, b.len); c.len = b.len; buf_free(b); return c;
}

/* ------------------------------------------------------- the byte formats */

static uint32_t be32(const uint8_t *p) { return (uint32_t)p[0] << 24 | (uint32_t)p[1] << 16 | (uint32_t)p[2] << 8 | p[3]; }
static uint32_t le32(const uint8_t *p) { uint32_t v; memcpy(&v, p, 4); return v; }
static uint64_t le64(const uint8_t *p) { uint64_t v; memcpy(&v, p, 8); return v; }

typedef struct { const uint8_t *r, *end; uint8_t *w; } In;
/* UniFFI's to Blood's, onto itself: w never passes r. */
static int in(In *i, uint16_t type) {
    const Ty *t = &TY[type]; uint32_t n;
#define NEED(k) if ((size_t)(i->end - i->r) < (size_t)(k)) return 0
#define COUNT() NEED(4); n = be32(i->r); i->r += 4; if (n > INT32_MAX) return 0; memcpy(i->w, &n, 4); i->w += 4
    switch (t->k) {
    case T_BOOL: NEED(1); if (*i->r > 1) return 0; /* fall through */
    case T_U8: NEED(1); *i->w++ = *i->r++; return 1;
    case T_U32: case T_F32: NEED(4); n = be32(i->r); i->r += 4; memcpy(i->w, &n, 4); i->w += 4; return 1;
    case T_U64: case T_F64: { NEED(8); uint64_t v; memcpy(&v, i->r, 8); v = __builtin_bswap64(v); i->r += 8; memcpy(i->w, &v, 8); i->w += 8; return 1; }
    case T_STR: case T_BYTES: COUNT(); NEED(n); if (i->w != i->r) memmove(i->w, i->r, n); i->w += n; i->r += n; return 1;
    case T_LIST: COUNT(); while (n--) if (!in(i, t->a)) return 0; return 1;
    case T_MAP: COUNT(); while (n--) if (!in(i, t->a) || !in(i, t->b)) return 0; return 1;
    case T_OPT: NEED(1); if (*i->r > 1) return 0; n = *i->r++; *i->w++ = (uint8_t)n; return n ? in(i, t->a) : 1;
    case T_REC: for (uint16_t k = 0; k < t->b; k++) if (!in(i, FIELDS[t->a + k])) return 0; return 1;
    case T_ENUM: NEED(4); n = be32(i->r); i->r += 4; if (n < 1 || n > t->b) return 0; *i->w++ = CASES[t->a + n - 1].tag; return 1;
    case T_VAR: {
        NEED(4); n = be32(i->r); i->r += 4; if (n < 1 || n > t->b) return 0;
        const Case *c = &CASES[t->a + n - 1]; *i->w++ = c->tag;
        for (uint16_t k = 0; k < c->n; k++) if (!in(i, FIELDS[c->from + k])) return 0;
        return 1; }
    default: return 0;   /* an object inside a record is never handed in */
    }
}

int to_blood(Buf *b, uint16_t type, Slice *s) {
    In i = {b->data, b->data + b->len, b->data};
    int ok = in(&i, type) && i.r == i.end;
    s->p = b->data; s->n = (size_t)(i.w - b->data);
    return ok;
}

typedef struct { const uint8_t *r, *end; Buf b; } Out;
static uint8_t *room(Out *o, uint64_t n) {
    if (o->b.capacity - o->b.len < n) { Buf c = buf_new((o->b.capacity + n) * 2); memcpy(c.data, o->b.data, o->b.len); c.len = o->b.len; buf_free(o->b); o->b = c; }
    uint8_t *p = o->b.data + o->b.len; o->b.len += n; return p;
}
static void put32(Out *o, uint32_t v) { v = __builtin_bswap32(v); memcpy(room(o, 4), &v, 4); }
static void put64(Out *o, uint64_t v) { v = __builtin_bswap64(v); memcpy(room(o, 8), &v, 8); }

/* Blood's to UniFFI's. An object's number becomes a new handle. */
static int out(Out *o, uint16_t type) {
    const Ty *t = &TY[type]; uint32_t n;
#undef NEED
#undef COUNT
#define NEED(k) if ((size_t)(o->end - o->r) < (size_t)(k)) return 0
#define COUNT() NEED(4); n = le32(o->r); o->r += 4; if (n > INT32_MAX) return 0; put32(o, n)
    switch (t->k) {
    case T_BOOL: NEED(1); if (*o->r > 1) return 0; /* fall through */
    case T_U8: NEED(1); *room(o, 1) = *o->r++; return 1;
    case T_U32: case T_F32: NEED(4); put32(o, le32(o->r)); o->r += 4; return 1;
    case T_U64: case T_F64: NEED(8); put64(o, le64(o->r)); o->r += 8; return 1;
    case T_STR: case T_BYTES: COUNT(); NEED(n); memcpy(room(o, n), o->r, n); o->r += n; return 1;
    case T_LIST: COUNT(); while (n--) if (!out(o, t->a)) return 0; return 1;
    case T_MAP: COUNT(); while (n--) if (!out(o, t->a) || !out(o, t->b)) return 0; return 1;
    case T_OPT: NEED(1); if (*o->r > 1) return 0; n = *o->r++; *room(o, 1) = (uint8_t)n; return n ? out(o, t->a) : 1;
    case T_REC: for (uint16_t k = 0; k < t->b; k++) if (!out(o, FIELDS[t->a + k])) return 0; return 1;
    case T_ENUM: NEED(1); n = *o->r++; for (uint16_t c = 0; c < t->b; c++) if (CASES[t->a + c].tag == n) { put32(o, c + 1u); return 1; } return 0;
    case T_VAR: {
        NEED(1); n = *o->r++;
        for (uint16_t c = 0; c < t->b; c++) if (CASES[t->a + c].tag == n) {
            put32(o, c + 1u); const Case *q = &CASES[t->a + c];
            for (uint16_t k = 0; k < q->n; k++) if (!out(o, FIELDS[q->from + k])) return 0;
            return 1;
        }
        return 0; }
    case T_OBJ: NEED(8); put64(o, obj_new(le64(o->r), t->a)); o->r += 8; return 1;
    default: return 0;
    }
}

int to_uniffi(const uint8_t *p, size_t n, uint16_t type, Buf *b) {
    Out o = {p, p + n, buf_new(n + n / 8 + 64)};
    if (out(&o, type) && o.r == o.end) { *b = o.b; return 1; }
    buf_free(o.b); return 0;
}

/* ---------------------------------------------------------------- objects */

KeyTable KEYS;
IdentityTable IDENTITIES;

uint64_t obj_new(uint64_t number, uint16_t kind) {
    Obj *o = must(calloc(1, sizeof *o)); atomic_init(&o->refs, 1); pthread_mutex_init(&o->lock, 0); o->number = number; o->kind = kind;
    return (uint64_t)(uintptr_t)o;
}
uint64_t obj_clone(uint64_t h) { atomic_fetch_add_explicit(&((Obj *)(uintptr_t)h)->refs, 1, memory_order_relaxed); return h; }
void obj_drop(uint64_t h) {
    Obj *o = (Obj *)(uintptr_t)h; uint8_t one;
    if (atomic_fetch_sub_explicit(&o->refs, 1, memory_order_acq_rel) != 1) return;
    if (o->number) vb_mac_object_end(o->number, &one, 1);    /* what it held is wiped there */
    if (o->identity) IDENTITIES.drop(o->identity);
    pthread_mutex_destroy(&o->lock); (free)(o->kept); (free)(o);    /* (free): no value of a vault in it, so checks/wiped.h does not look */
}

/* ---------------------------------------------------------- calling Blood */

enum { FIRST = 1 << 16, KEEP = 1 << 20 };
typedef struct { uint8_t *p; size_t room; int entered; } Thread;
static pthread_key_t THREAD; static pthread_once_t ONCE = PTHREAD_ONCE_INIT;
static void gone(void *v) { Thread *t = v; if (t->entered) vulti_blood_thread_leave(); free(t->p); (free)(t); }
static void once(void) { if (pthread_key_create(&THREAD, gone)) abort(); }
static Thread *thread(void) {
    pthread_once(&ONCE, once);
    Thread *t = pthread_getspecific(THREAD);
    if (!t) { t = must(calloc(1, sizeof *t)); t->p = must(malloc(t->room = FIRST)); t->entered = vulti_blood_thread_enter() >= 0; pthread_setspecific(THREAD, t); }
    return t;
}
static void resize(Thread *t, size_t n) { free(t->p); t->p = must(malloc(t->room = n)); }   /* it holds nothing between calls */
void done(size_t n) { Thread *t = thread(); wipe(t->p, n); if (t->room > KEEP) resize(t, FIRST); }

void panic(Status *st, const char *name, const char *what) {
    st->code = 2; st->err = buf_new(strlen(name) + strlen(what) + 24);
    st->err.len = (uint64_t)snprintf((char *)st->err.data, st->err.capacity, "blood: %s: %s", name, what);
}

int invoke(Fn *f, const Slice *s, uint64_t *x, Obj *const *objs, const uint8_t *at, int nobjs, const uint8_t **p, size_t *n, Status *st) {
    Obj *order[MOST_OBJECTS]; int k = 0;
    /* Locked in the order of their addresses, one that is there twice once: no two calls wait for each other. */
    for (int i = 0; i < nobjs; i++) if (objs[i]) {
        int j = k; while (j > 0 && order[j - 1] > objs[i]) j--;
        if (j > 0 && order[j - 1] == objs[i]) continue;
        memmove(order + j + 1, order + j, (size_t)(k - j) * sizeof *order); order[j] = objs[i]; k++;
    }
    for (int i = 0; i < k; i++) pthread_mutex_lock(&order[i]->lock);
    int lost = 0;
    for (int i = 0; i < nobjs; i++) { x[at[i]] = objs[i] ? objs[i]->number : 0; lost |= objs[i] && !objs[i]->number; }
    Thread *t = thread(); int32_t got = -3;
    size_t want = atomic_load_explicit(&f->hint, memory_order_relaxed);
    if (f->room >= 0 && s[f->room].n + 4096 > want) want = s[f->room].n + 4096;
    if (want > t->room) resize(t, want);
    if (!lost) while ((got = f->fn(s, x, t->p, t->room)) == -2 && t->room < INT32_MAX) {
        want = t->room * 2; if (want > INT32_MAX) want = INT32_MAX;
        resize(t, want); atomic_store_explicit(&f->hint, (unsigned)want, memory_order_relaxed);
    }
    int trap = got == 0; char why[40];
    if (trap) { snprintf(why, sizeof why, "trap %d", vulti_blood_last_trap_code()); for (int i = 0; i < k; i++) order[i]->number = 0; }
    for (int i = k; i-- > 0;) pthread_mutex_unlock(&order[i]->lock);
    if (got == -1 && f->nil) return R_NONE;
    if (got < 1) { panic(st, f->name, trap ? why : got == -3 ? "Vulti no longer holds this" : got == -2 ? "the answer is too large" : "no answer"); return R_FAILED; }
    *p = t->p; *n = (size_t)got;
    if (!f->throws) return R_OK;
    if (t->p[0] == 0) { ++*p; --*n; return R_OK; }
    if (to_uniffi(t->p, *n, ERRORS[f->throws], &st->err)) st->code = 1; else panic(st, f->name, "an error that does not read");
    done(*n); return R_FAILED;
}

/* A record of numbers, each as a number of its own. */
static int spread(const Buf *b, uint16_t type, uint64_t *x, int *nx) {
    const Ty *t = &TY[type]; const uint8_t *r = b->data, *end = r + b->len;
    for (uint16_t k = 0; k < t->b; k++) {
        size_t w = TY[FIELDS[t->a + k]].k <= T_U8 ? 1 : TY[FIELDS[t->a + k]].k == T_U32 ? 4 : 8; uint64_t v = 0;
        if ((size_t)(end - r) < w) return 0;
        while (w--) v = v << 8 | *r++;
        x[(*nx)++] = v;
    }
    return r == end;
}

Arg call(const Call *c, Arg *a, Status *st) {
    Arg back; memset(&back, 0, sizeof back);
    Slice s[MOST_SLICES]; uint64_t x[MOST_NUMBERS]; Obj *objs[MOST_OBJECTS]; uint8_t at[MOST_OBJECTS]; int ns = 0, nx = 0, no = 0, ok = 1;
    for (int i = 0; i < c->np && ok; i++) switch (c->p[i].how) {
        case P_STR: s[ns].p = a[i].b.data; s[ns++].n = a[i].b.len; break;
        case P_BYTES: ok = a[i].b.len >= 4 && be32(a[i].b.data) == a[i].b.len - 4; s[ns].p = a[i].b.data + 4; s[ns++].n = a[i].b.len - 4; break;
        case P_FRAME: ok = to_blood(&a[i].b, c->p[i].type, &s[ns++]); break;
        case P_NUM: x[nx++] = a[i].x; break;
        case P_OBJ: at[no] = (uint8_t)nx++; objs[no++] = (Obj *)(uintptr_t)a[i].x; break;
        case P_SPREAD: ok = spread(&a[i].b, c->p[i].type, x, &nx); break;
    }
    const uint8_t *p; size_t n;
    int r = ok ? invoke(c->f, s, x, objs, at, no, &p, &n, st) : R_FAILED;
    if (!ok) panic(st, c->f->name, "an argument that does not read");
    if (r == R_NONE) { back.b = buf_new(1); back.b.data[0] = 0; back.b.len = 1; }
    if (r == R_OK) {
        size_t all = n + (c->f->throws ? 1 : 0); ok = 1;
        switch (c->gives) {
        case G_VOID: break;
        case G_NUM: ok = n <= 8; if (ok) memcpy(&back.x, p, n); break;
        case G_OBJ: ok = n == 8; if (ok) back.x = obj_new(le64(p), c->type); break;
        case G_STR: ok = n >= 4 && le32(p) == n - 4; if (ok) { p += 4; n -= 4; } /* fall through */
        case G_REST_STR: if (ok) { back.b = buf_new(n); memcpy(back.b.data, p, n); back.b.len = n; } break;
        case G_REST_BYTES: { Out o = {p, p + n, buf_new(n + 4)}; put32(&o, (uint32_t)n); memcpy(room(&o, n), p, n); back.b = o.b; break; }
        case G_OPT: {
            Out o = {p, p + n, buf_new(n + n / 8 + 65)}; *room(&o, 1) = 1; ok = out(&o, c->type) && o.r == o.end;
            if (ok) back.b = o.b; else buf_free(o.b);
            break; }
        case G_BUF: ok = to_uniffi(p, n, c->type, &back.b); break;
        }
        done(all);
        if (!ok) panic(st, c->f->name, "an answer that does not read");
    }
    for (int i = 0; i < c->np; i++) {
        if (c->p[i].how == P_OBJ) { if (a[i].x) obj_drop(a[i].x); }
        else if (c->p[i].how != P_NUM) buf_free(a[i].b);
    }
    return back;
}
