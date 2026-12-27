/* A libvulti_ffi that asks both cores: every call goes to the Rust's library and to ours, and what they answer is compared, byte for byte.
 * The app's suites, run with it, are the differential. Generated part: twin.py. TESTS ONLY: it keeps random bytes and secrets. */
#include <pthread.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>
typedef struct { uint64_t capacity, len; uint8_t *data; } Buf;
typedef struct { int8_t code; Buf err; } Status;
typedef struct { int32_t len; const uint8_t *data; } Foreign;
#define EXPORT __attribute__((visibility("default")))
/* UniFFI's types, read from the Kotlin alone: nothing here comes of the tables of the library under test. */
enum { W1, W4, W8, WTEXT, WLIST, WOPT, WMAP, WREC, WVAR, WOBJ, WNONE };
typedef struct { uint8_t k; uint16_t a, b; } Wt;
typedef struct { uint16_t from, n; } Wc;
extern const Wt WT[];
extern const uint16_t WF[];
extern const Wc WC[];
typedef union { Buf b; uint64_t x; } Arg;
enum { ANUM, ABUF, ARAW, AOBJ, AFOREIGN, AVOID };        /* RAW: a top level text, which has no length in front */
enum { SAME, REBUILD, MORE_RANDOM, OWN_ORDER, LIST_OUT, LIST_IN, NOT_INSIDE };          /* what twin.c says of a call that is not to be compared as all are */
typedef struct { uint8_t how; uint16_t type; } Par;
typedef struct { const char *name; uint8_t np; Par p[8]; Par gives; Arg (*go)(void *, Arg *, Status *); uint8_t rule; void *r, *b; atomic_long calls, refused, wrong, ns_r, ns_b; } Twin;
extern Twin *const ALL[];
extern const int ALL_N;
Arg twin(Twin *t, Arg *a, Status *st);
uint64_t twin_clone(uint64_t h);
void twin_free(uint64_t h);
