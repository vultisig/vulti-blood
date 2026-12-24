/* A secret written with an escape, through one call of a Blood library; then
 * this program wipes its buffers and looks through all the memory it can
 * write. For vb_kit::escaped_leaks. macOS only.
 * argv: the library; the symbol; how it is called (`shape`, below); the JSON,
 * '@' in it standing for the secret; the escape (`ESCAPES`; "every": each
 * letter as \uXXXX; "between": a quote after each); the letters in the secret; "control" to leave a copy on
 * purpose instead of the call, else "call". Prints the result, then the places off the stack and
 * on it that hold eight bytes in a row of the secret, as it reads or as it is
 * written. */
#define __STDC_WANT_LIB_EXT1__ 1
#include "vb_scan.h"
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define CAP (1 << 16)
static uint8_t in[CAP], framed[CAP], out[CAP];
/* Volatile, or the compiler sees that nobody reads it and leaves it out. */
static volatile uint8_t kept[256];

/* The secret as it reads and as it is written, both masked. */
static uint8_t plain[256], written[2048];
static size_t plain_len, written_len;

static const struct { const char *name, *written, *reads; } ESCAPES[] = {
    {"newline", "\\n", "\n"},         {"tab", "\\t", "\t"},
    {"return", "\\r", "\r"},          {"backspace", "\\b", "\b"},
    {"formfeed", "\\f", "\f"},        {"quote", "\\\"", "\""},
    {"backslash", "\\\\", "\\"},      {"slash", "\\/", "/"},
    {"letter", "\\u0051", "Q"},       {"two_bytes", "\\u00e9", "\xc3\xa9"},
    {"three_bytes", "\\u20AC", "\xe2\x82\xac"},
    {"pair", "\\ud83d\\uDE00", "\xf0\x9f\x98\x80"},
};

static void add(uint8_t *to, size_t *n, const char *s, size_t len) {
    for (size_t i = 0; i < len; i++) to[(*n)++] = (uint8_t)s[i] ^ VB_MASK;
}

static int make(const char *escape, size_t letters) {
    char s[128];
    if (letters > sizeof s) return 0;
    vb_secret(s, letters, 7);
    int found = 0;
    if (!strcmp(escape, "every")) {
        for (size_t i = 0; i < letters; i++) {
            char u[7];
            snprintf(u, sizeof u, "\\u%04x", (unsigned char)s[i]);
            add(written, &written_len, u, 6);
            memset_s(u, sizeof u, 0, sizeof u);
        }
        add(plain, &plain_len, s, letters);
        found = 1;
    }
    if (!strcmp(escape, "between")) {
        for (size_t i = 0; i < letters / 2; i++) {
            add(plain, &plain_len, s + i, 1);
            add(plain, &plain_len, "\"", 1);
            add(written, &written_len, s + i, 1);
            add(written, &written_len, "\\\"", 2);
        }
        found = 1;
    }
    for (size_t e = 0; e < sizeof ESCAPES / sizeof *ESCAPES; e++) {
        if (strcmp(escape, ESCAPES[e].name)) continue;
        size_t half = letters / 2;
        add(plain, &plain_len, s, half);
        add(plain, &plain_len, ESCAPES[e].reads, strlen(ESCAPES[e].reads));
        add(plain, &plain_len, s + half, letters - half);
        add(written, &written_len, s, half);
        add(written, &written_len, ESCAPES[e].written, strlen(ESCAPES[e].written));
        add(written, &written_len, s + half, letters - half);
        found = 1;
    }
    memset_s(s, sizeof s, 0, sizeof s);
    return found;
}

static size_t fill(uint8_t *to, const char *text) {
    size_t n = 0;
    for (; *text; text++) {
        if (*text != '@') to[n++] = (uint8_t)*text;
        else for (size_t i = 0; i < written_len; i++) to[n++] = written[i] ^ VB_MASK;
    }
    return n;
}

/* A list of one: its count, its length, and it. */
static size_t list(const uint8_t *json, size_t n) {
    uint32_t one = 1, len = (uint32_t)n;
    memcpy(framed, &one, 4);
    memcpy(framed + 4, &len, 4);
    memcpy(framed + 8, json, n);
    return n + 8;
}

typedef const uint8_t *P;

int main(int argc, char **argv) {
    void *lib = argc == 8 ? dlopen(argv[1], RTLD_NOW) : NULL;
    void *f = lib ? dlsym(lib, argv[2]) : NULL;
    if (!f || !make(argv[5], strtoul(argv[6], NULL, 10))) return 1;
    const char *shape = argv[3];
    size_t n = fill(in, argv[4]);
    static const uint8_t nothing[4], key[32] = {1, 2, 3};
    int32_t r;
    if (!strcmp(argv[7], "control")) {
        r = 1;
        for (size_t i = 0; i < plain_len; i++) kept[i] = plain[i] ^ VB_MASK;
    } else if (!strcmp(shape, "one")) {
        r = ((int32_t (*)(P, size_t, uint8_t *, size_t))f)(in, n, out, CAP);
    } else if (!strcmp(shape, "twice")) {
        r = ((int32_t (*)(P, size_t, P, size_t, uint8_t *, size_t))f)(in, n, in, n, out, CAP);
    } else if (!strcmp(shape, "list")) {
        size_t m = list(in, n);
        r = ((int32_t (*)(P, size_t, uint8_t *, size_t))f)(framed, m, out, CAP);
    } else if (!strcmp(shape, "analyze")) {
        size_t m = list(in, n);
        r = ((int32_t (*)(P, size_t, uint64_t, P, size_t, uint8_t *, size_t))f)(framed, m, 2000000000, nothing, 4, out, CAP);
    } else if (!strcmp(shape, "at")) {
        r = ((int32_t (*)(P, size_t, uint64_t, uint8_t *, size_t))f)(in, n, 59, out, CAP);
    } else if (!strcmp(shape, "piece")) {
        r = ((int32_t (*)(P, size_t, uint64_t, P, size_t, uint8_t *, size_t))f)(in, n, 1, key, 32, out, CAP);
    } else if (!strcmp(shape, "plan")) {
        /* One entry with a root of its own, and no codes. */
        static const uint8_t roots[] = {1, 0, 0, 0, 0, 0, 0, 0, 0};
        r = ((int32_t (*)(P, size_t, P, size_t, P, size_t, uint8_t *, size_t))f)(in, n, roots, 9, nothing, 4, out, CAP);
    } else {
        return 2;
    }
    memset_s(in, CAP, 0, CAP);
    memset_s(framed, CAP, 0, CAP);
    memset_s(out, CAP, 0, CAP);
    vb_needles_of_masked(plain, plain_len);
    vb_needles_of_masked(written, written_len);
    int heap, stack;
    vb_scan(vb_match_needles, &heap, &stack);
    printf("%d %d %d\n", r, heap, stack);
}
