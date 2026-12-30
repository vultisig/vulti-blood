/* For wipe.rs: logins with made-up passwords through the calls of
 * ../../../seam/health.h that read one, each call in a run of its own; then this
 * program wipes its buffers and looks through all the memory it can write.
 * argv: the library; the call, or "control" (one copy left on purpose); the
 * letters in a password. Prints the result, then the places off the stack that
 * hold eight bytes of the password in use, and on it; then the same of the
 * password before it. */
#define __STDC_WANT_LIB_EXT1__ 1
#include "vb_scan.h"
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef int32_t (*one_fn)(const uint8_t *, size_t, uint8_t *, size_t);
typedef int32_t (*two_fn)(const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);
typedef int32_t (*analyze_fn)(const uint8_t *, size_t, uint64_t, const uint8_t *, size_t, uint8_t *, size_t);
typedef int32_t (*usage_fn)(const uint8_t *, size_t, uint64_t, const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);

#define CAP (1 << 20)
static uint8_t in[CAP], out[CAP], kept[128];
static uint8_t masked[2][128];
static size_t length;

static char *put_secret(char *at, int kind) {
    vb_secret(at, length, kind + 1);
    for (size_t i = 0; i < length; i++) masked[kind][i] = at[i] ^ VB_MASK;
    return at + length;
}

/* `text` at `to`, '@' the password in use and '%' the one before it. */
static size_t fill(uint8_t *to, const char *text) {
    char *at = (char *)to;
    for (const char *t = text; *t; t++) {
        if (*t == '@' || *t == '%') at = put_secret(at, *t == '%');
        else *at++ = *t;
    }
    return at - (char *)to;
}

#define ENTRY(id, host)                                                                                     \
    "{\"id\":\"" id "\",\"host\":\"" host "\",\"username\":\"bob\",\"password\":\"@\",\"notes\":\"\","       \
    "\"quick\":false,\"created_at\":1,\"updated_at\":2,"                                                    \
    "\"password_history\":[{\"password\":\"%\",\"replaced_at\":1}]}"

/* Sixty logins, two hosts and one password: reused, and more than one batch. */
static size_t entries(int refused) {
    uint32_t n = 60;
    memcpy(in, &n, 4);
    size_t at = 4;
    for (uint32_t i = 0; i < n; i++) {
        uint32_t len = fill(in + at + 4, i % 2 ? ENTRY("b", "other.org") : ENTRY("a", "shop.com"));
        if (refused && i == n - 1) len--; /* the last one cut short */
        memcpy(in + at, &len, 4);
        at += 4 + len;
    }
    return at;
}

int main(int argc, char **argv) {
    void *lib = argc == 4 ? dlopen(argv[1], RTLD_NOW) : NULL;
    if (!lib) return 1;
    const char *op = argv[2];
    length = strtoul(argv[3], NULL, 10);
    one_fn prefix = (one_fn)dlsym(lib, "vb_health_breach_prefix");
    two_fn count = (two_fn)dlsym(lib, "vb_health_breach_count");
    one_fn prefixes = (one_fn)dlsym(lib, "vb_health_breach_prefixes");
    analyze_fn analyze = (analyze_fn)dlsym(lib, "vb_health_analyze");
    usage_fn with_usage = (usage_fn)dlsym(lib, "vb_health_analyze_with_usage");
    one_fn bits = (one_fn)dlsym(lib, "vb_health_estimate_bits");
    if (!prefix || !count || !prefixes || !analyze || !with_usage || !bits) return 2;
    static const uint8_t none[4] = {0};
    size_t n;
    int32_t r;
    if (!strcmp(op, "control")) {
        n = fill(in, "@");
        r = bits(in, n, out, CAP);
        memcpy(kept, in, length);
    } else if (!strcmp(op, "breach_prefix")) {
        n = fill(in, "@");
        r = prefix(in, n, out, CAP);
    } else if (!strcmp(op, "breach_count")) {
        n = fill(in, "@");
        r = count(in, n, (const uint8_t *)"0000:1", 6, out, CAP);
    } else if (!strcmp(op, "estimate_bits")) {
        n = fill(in, "@");
        r = bits(in, n, out, CAP);
    } else if (!strcmp(op, "breach_prefixes")) {
        n = entries(0);
        r = prefixes(in, n, out, CAP);
    } else if (!strcmp(op, "analyze")) {
        n = entries(0);
        r = analyze(in, n, 2000000000, none, 4, out, CAP);
    } else if (!strcmp(op, "analyze_with_usage")) {
        n = entries(0);
        r = with_usage(in, n, 2000000000, none, 4, none, 4, out, CAP);
    } else if (!strcmp(op, "refused_ranges")) {
        n = entries(0);
        r = analyze(in, n, 2000000000, none, 3, out, CAP);
    } else if (!strcmp(op, "escaped")) {
        /* The password written with an escape: the reader has to copy it. */
        static const char head[] = "\1\0\0\0";
        memcpy(in, head, 4);
        uint32_t len = fill(in + 8, "{\"id\":\"a\",\"host\":\"shop.com\",\"username\":\"bob\",\"password\":\"\\n@\",\"notes\":\"\",\"quick\":false,\"updated_at\":2}");
        memcpy(in + 4, &len, 4);
        n = 8 + len;
        r = analyze(in, n, 2000000000, none, 4, out, CAP);
    } else if (!strcmp(op, "refused")) {
        n = entries(1);
        r = analyze(in, n, 2000000000, none, 4, out, CAP);
    } else {
        return 3;
    }
    memset_s(in, CAP, 0, CAP);
    memset_s(out, CAP, 0, CAP);
    printf("%d", r);
    for (int k = 0; k < 2; k++) {
        int used = 0;
        for (size_t i = 0; i < length; i++) used |= masked[k][i];
        vb_needles_clear();
        if (used) vb_needles_of_masked(masked[k], length);
        int heap, stack;
        vb_scan(vb_match_needles, &heap, &stack);
        printf(" %d %d", heap, stack);
    }
    printf("\n");
}
