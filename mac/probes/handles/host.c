/* What std.hot's handles do when the callers are C: see handles.blood. */
#include "handles.h"
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int bad;
#define CHECK(c, ...) do { int ok_ = (c); printf("%s  ", ok_ ? "ok  " : "FAIL"); printf(__VA_ARGS__); puts(""); bad += !ok_; } while (0)
#define ADD(h, s) rh_add(h, (const uint8_t *)(s), strlen(s))

static void *add(void *h) { return (void *)(intptr_t)ADD(*(uint64_t *)h, "from a thread"); }
static intptr_t elsewhere(uint64_t h) { pthread_t t; void *r; pthread_create(&t, 0, add, &h); pthread_join(t, &r); return (intptr_t)r; }
static void *many(void *h) {
    intptr_t busy = 0;
    for (int i = 0; i < 100000; i++) busy += ADD(*(uint64_t *)h, "x") < 0;
    return (void *)busy;
}

int main(void) {
    uint64_t a = rh_new(0), b = rh_new(1), o = rh_other(7);
    CHECK(a && b && a != b, "two objects live between calls");
    CHECK(ADD(a, "one") == 1 && ADD(a, "three") == 2 && ADD(b, "x") == 1 && rh_bytes(a) == 8, "each keeps its own state, on the heap");
    CHECK(rh_bytes(o) == -1 && rh_bytes(0) == -1 && rh_bytes(12345) == -1, "another type's handle, 0 and a made-up one are refused, no trap");
    CHECK(elsewhere(a) == -1, "box_new: another thread is refused");
    CHECK(elsewhere(b) == 2, "box_new_shared: another thread may use it");

    pthread_t t[4]; intptr_t busy = 0; int64_t before = rh_bytes(b);
    for (int i = 0; i < 4; i++) pthread_create(&t[i], 0, many, &b);
    for (int i = 0; i < 4; i++) { void *r; pthread_join(t[i], &r); busy += (intptr_t)r; }
    printf("info  4 threads, 400000 calls on one shared object: %ld refused as busy\n", (long)busy);
    CHECK(rh_bytes(b) - before == 400000 - busy, "and what was not refused was all done");

    CHECK(rh_divide(a, 5) == 20, "a call that goes well");
    int64_t r = rh_divide(a, 0); unsigned code = blood_last_trap_code();
    CHECK(code != 0, "a trap while the object is lent returns %ld, code %u", (long)r, code);
    r = rh_bytes(a);
    printf("info  after that trap the object answers %ld: %s\n", (long)r, r == -1 ? "lost for good" : "still usable");
    printf("info  and freeing it says %u\n", rh_free(a));

    CHECK(rh_free(b) == 1 && rh_free(b) == 0 && rh_bytes(b) == -1, "freed once; a second free and a use after it are refused");
    uint64_t c = rh_new(1);
    CHECK(c != b && rh_bytes(b) == -1 && rh_bytes(c) == 0, "a new object does not answer to an old handle");
    for (int i = 0; i < 1000000; i++) { uint64_t h = rh_new(1); if (!h || !rh_free(h)) { bad++; puts("FAIL  reuse"); break; } }
    printf("ok    1000000 made and freed\n");
    int n = 0;
    while (n < 200000 && rh_new(1)) n++;
    printf("info  %d more kept at once, then: code %u\n", n, (unsigned)blood_last_trap_code());
    CHECK(rh_bytes(c) == 0, "an older one still works then");
    return bad != 0;
}
