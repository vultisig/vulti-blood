/* For Module::leaks (src/lib.rs): one call of a Blood library that calls
 * cryptography, in a process of its own; then this program wipes its buffers,
 * releases every handle it made and looks through all the memory it can write.
 *
 * argv: the Blood library; the library of seam/crypto.h; the function;
 * "call", or "control" (each secret left once on purpose); the seed in hex;
 * the arguments: b<hex> a slice, n<number>, d<hex> a device key's scalar,
 * t<hex> a key's bytes;
 * "--"; for each secret its name and k<hex>, or o<at>:<n> (bytes of the
 * output), or h<at>:<n> (the bytes that hex digits of the output stand for).
 * All hex but the seed's is masked (byte ^ 0x55), so that no secret stands in
 * the arguments. Prints the result, then for each secret its name, the places
 * off the stack that hold eight bytes of it, and on it. */
#define __STDC_WANT_LIB_EXT1__ 1
#include "vb_scan.h"
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef int64_t (*words_fn)(uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t,
                            uint64_t, uint64_t, uint64_t, uint64_t);

#define CAP (1 << 20)
#define ARGS 8
#define SECRETS 12
static uint8_t in[CAP], out[CAP], planted[1 << 12];
static uint8_t masked[SECRETS][512];
static size_t lengths[SECRETS];

static int digit(char c) { return c <= '9' ? c - '0' : c - 'a' + 10; }

/* The bytes of `hex` with `mask` taken off, at `to`: how many. */
static size_t bytes(uint8_t *to, const char *hex, uint8_t mask) {
    size_t n = strlen(hex) / 2;
    for (size_t i = 0; i < n; i++) to[i] = (uint8_t)(digit(hex[2 * i]) << 4 | digit(hex[2 * i + 1])) ^ mask;
    return n;
}

int main(int argc, char **argv) {
    if (argc < 7) return 1;
    void *blood = dlopen(argv[1], RTLD_NOW), *crypto = dlopen(argv[2], RTLD_NOW);
    if (!blood || !crypto) return 2;
    words_fn f = (words_fn)dlsym(blood, argv[3]);
    int32_t (*trap)(void) = (int32_t(*)(void))dlsym(blood, "blood_last_trap_code");
    int64_t (*seed)(const uint8_t *, size_t) = (int64_t(*)(const uint8_t *, size_t))dlsym(crypto, "vc_test_seed");
    int64_t (*device)(const uint8_t *, size_t) = (int64_t(*)(const uint8_t *, size_t))dlsym(crypto, "vc_test_device");
    int64_t (*key)(uint64_t, const uint8_t *, size_t) = (int64_t(*)(uint64_t, const uint8_t *, size_t))dlsym(crypto, "vc_test_secret");
    int64_t (*release)(uint64_t) = (int64_t(*)(uint64_t))dlsym(crypto, "vc_release");
    int64_t (*live)(void) = (int64_t(*)(void))dlsym(crypto, "vc_live");
    if (!f || !trap || !seed || !device || !key || !release || !live) return 3;

    uint8_t s[256];
    if (seed(s, bytes(s, argv[5], 0)) != 0) return 4;
    uint64_t w[12] = {0}, handles[ARGS];
    int n = 0, held = 0, a = 6;
    size_t at = 0;
    for (; a < argc && strcmp(argv[a], "--"); a++) {
        if (argv[a][0] == 'n') {
            w[n++] = strtoull(argv[a] + 1, NULL, 10);
            continue;
        }
        size_t len = bytes(in + at, argv[a] + 1, VB_MASK);
        if (argv[a][0] == 'd' || argv[a][0] == 't') {
            int64_t h = argv[a][0] == 'd' ? device(in + at, len) : key(0, in + at, len);
            if (h <= 0) return 5;
            w[n++] = handles[held++] = (uint64_t)h;
        } else {
            w[n++] = (uint64_t)(in + at);
            w[n++] = len;
        }
        at += len;
    }
    w[n++] = (uint64_t)out;
    w[n++] = CAP;
    int32_t r = (int32_t)f(w[0], w[1], w[2], w[3], w[4], w[5], w[6], w[7], w[8], w[9], w[10], w[11]);
    if (trap()) return 6;
    if (seed(NULL, 0) != 0) return 7;
    for (int i = 0; i < held; i++) release(handles[i]);
    if (live() != 0) return 8;

    int secrets = 0;
    const char *names[SECRETS];
    for (a++; a + 1 < argc && secrets < SECRETS; a += 2, secrets++) {
        const char *what = argv[a + 1];
        uint8_t *to = masked[secrets];
        names[secrets] = argv[a];
        if (what[0] == 'k') {
            lengths[secrets] = bytes(to, what + 1, 0);
            continue;
        }
        char *colon;
        size_t from = strtoul(what + 1, &colon, 10), len = strtoul(colon + 1, NULL, 10);
        if (what[0] == 'h') len /= 2;
        for (size_t i = 0; i < len; i++)
            to[i] = (what[0] == 'o' ? out[from + i] : digit(out[from + 2 * i]) << 4 | digit(out[from + 2 * i + 1])) ^ VB_MASK;
        lengths[secrets] = len;
    }
    memset_s(in, CAP, 0, CAP);
    memset_s(out, CAP, 0, CAP);
    if (!strcmp(argv[4], "control"))
        for (size_t i = 0, p = 0; i < (size_t)secrets; i++)
            for (size_t k = 0; k < lengths[i]; k++) ((volatile uint8_t *)planted)[p++] = masked[i][k] ^ VB_MASK;
    printf("%d", r);
    for (int i = 0; i < secrets; i++) {
        vb_needles_clear();
        vb_needles_of_masked(masked[i], lengths[i]);
        int heap, stack;
        vb_scan(vb_match_needles, &heap, &stack);
        printf(" %s %d %d", names[i], heap, stack);
    }
    printf("\n");
    return 0;
}
