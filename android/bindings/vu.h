/* UniFFI's C interface of vulti-ffi over the Blood core: what generate.py's file and calls.c share. See reports/android/bindings.md.
 * EXPERIMENT. Nothing ships; no cryptographer has read any of it. */
#ifndef VU_H
#define VU_H
#include <stdatomic.h>
#include <pthread.h>
#include <stddef.h>
#include <stdint.h>

/* ---- UniFFI's side */
typedef struct { uint64_t capacity, len; uint8_t *data; } Buf;
typedef struct { int8_t code; Buf err; } Status;            /* code: 0, 1 an error of the call's type, 2 a panic with a text */
typedef struct { int32_t len; const uint8_t *data; } Foreign;
#define EXPORT __attribute__((visibility("default")))

Buf buf_new(uint64_t room);                                  /* never NULL */
void buf_free(Buf b);                                        /* wiped first, unlike Rust's */
void wipe(void *p, size_t n);

/* ---- types, as both sides write them: UniFFI big-endian, Blood little-endian */
enum { T_BOOL, T_U8, T_U32, T_U64, T_F32, T_F64, T_STR, T_BYTES, T_LIST, T_OPT, T_MAP, T_REC, T_ENUM, T_VAR, T_OBJ, T_NONE };
typedef struct { uint8_t k; uint16_t a, b; } Ty;             /* LIST, OPT: a; MAP: a, b; REC: b of FIELDS from a; VAR: b of CASES from a; ENUM: the same, without fields; OBJ: a kind */
typedef struct { uint8_t tag; uint16_t from, n; } Case;      /* UniFFI's number is its place, Blood's its tag */
extern const Ty TY[];
extern const uint16_t FIELDS[];
extern const Case CASES[];

typedef struct { const uint8_t *p; size_t n; } Slice;
int to_blood(Buf *b, uint16_t type, Slice *s);               /* in place, as nothing grows on the way. 0: not framed as the type says */
int to_uniffi(const uint8_t *p, size_t n, uint16_t type, Buf *out);

/* ---- objects: a handle is the address of one of these */
typedef struct Obj {
    atomic_long refs; pthread_mutex_t lock; uint64_t number; uint16_t kind; uint64_t identity; atomic_uint coming;
    /* An answer of this object that never changes, as UniFFI's bytes. PUBLIC values alone, never a secret: it is freed and not wiped. From malloc, set before
     * the first handle is given out and never after, as `number` is, so it is read without the lock. NULL: ask the core. Nobody sets it here; the watch does. */
    uint8_t *kept; size_t kept_n;
} Obj;
uint64_t obj_new(uint64_t number, uint16_t kind);
uint64_t obj_clone(uint64_t handle);
void obj_drop(uint64_t handle);

/* ---- a function of Blood's */
typedef struct { int32_t (*fn)(const Slice *, const uint64_t *, uint8_t *, size_t); const char *name; uint8_t throws, nil; int8_t room; atomic_uint hint; } Fn;
enum { R_OK, R_NONE, R_FAILED };                             /* FAILED: the status says it */
/* Calls f with the objects locked and their numbers put in x[at[i]]. *p, *n: the answer in the thread's buffer, without its first byte
 * if it has an error type; good till the next call on this thread. A callback may make one: copy it before. */
int invoke(Fn *f, const Slice *s, uint64_t *x, Obj *const *objs, const uint8_t *at, int nobjs, const uint8_t **p, size_t *n, Status *st);
void done(size_t n);                                         /* wipes the answer */
void panic(Status *st, const char *name, const char *what);
extern const uint16_t ERRORS[];                              /* by Fn.throws */

/* ---- one to one calls */
enum { P_STR, P_BYTES, P_FRAME, P_NUM, P_OBJ, P_SPREAD };    /* SPREAD: a record's fields, one number each */
typedef struct { uint8_t how; uint16_t type; } Par;
typedef union { Buf b; uint64_t x; } Arg;
enum { G_VOID, G_NUM, G_OBJ, G_STR, G_BUF, G_REST_STR, G_REST_BYTES, G_OPT };   /* OPT: Blood's "none" is UniFFI's */
enum { MOST_PARAMS = 8, MOST_SLICES = 8, MOST_NUMBERS = 10, MOST_OBJECTS = 6 };   /* generate.py holds every call against them */
typedef struct { Fn *f; uint8_t np; Par p[MOST_PARAMS]; uint8_t gives; uint16_t type; } Call;
Arg call(const Call *c, Arg *a, Status *st);

/* ---- the app's own objects */
typedef struct { void (*drop)(uint64_t); uint64_t (*clone)(uint64_t); void (*ecdh)(uint64_t, Buf, Buf *, Status *); } KeyTable;
typedef struct {
    void (*drop)(uint64_t); uint64_t (*clone)(uint64_t);
    void (*public_key)(uint64_t, Buf *, Status *); void (*sign)(uint64_t, Buf, Buf *, Status *); void (*pq_seed)(uint64_t, Buf *, Status *);
} IdentityTable;
extern KeyTable KEYS;
extern IdentityTable IDENTITIES;
#endif
