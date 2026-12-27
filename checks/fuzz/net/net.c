/* The fuzzer of the network packages: FZ=<target> ./net [libFuzzer's options] corpus/<target>. Blood alone; a trap, a promise
 * that does not hold, a hang or a memory fault stops it. */
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define ALL(X) X(dns) X(bonjour) X(derp) X(node) X(disco) X(wireguard) X(tcp) X(tcaddr) X(relaymap) X(fetch) X(cert) X(tls)
#define DECLARE(n) int32_t fz_##n(const uint8_t *, size_t);
ALL(DECLARE)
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
