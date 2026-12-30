/* For wipe.rs: entries full of made-up secrets through every call of
 * ../../../seam/merge.h, each call in a run of its own; then this program wipes
 * its buffers and looks through all the memory it can write.
 * argv: the library; the call, or "control" (one copy left on purpose); the
 * letters in a secret. Prints the result, then for each secret its name, the
 * places off the stack that hold eight bytes of it, and on it. */
#define __STDC_WANT_LIB_EXT1__ 1
#include "vb_scan.h"
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef int32_t (*one_fn)(const uint8_t *, size_t, uint8_t *, size_t);
typedef int32_t (*two_fn)(const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);

enum { PASSWORD, OLDER, NOTES, NOTE_LINE, CODE, PAST, FIELD, FILE_KEY, PASSKEY, PASSKEY_HEX, ITEM_TITLE, ITEM_NAME, KINDS };
static const char *NAMES[KINDS] = {"password", "older_password", "notes", "note_line", "totp_secret",
                                   "past_password", "item_field", "file_key", "passkey_key", "passkey_hex", "item_title", "item_field_name"};

#define CAP (1 << 16)
static uint8_t in[CAP], second[CAP], out[CAP], kept[128];
static uint8_t masked[KINDS][128];
static size_t length;

/* The secret of a kind, written at `at`; a masked copy is kept. The
 * passkey's key is written in hex, as an entry has it: both forms are sought. */
static char *put_secret(char *at, int kind) {
    vb_secret(at, length, kind + 1);
    for (size_t i = 0; i < length; i++) masked[kind][i] = at[i] ^ VB_MASK;
    if (kind != PASSKEY) return at + length;
    for (size_t i = length; i-- > 0;) {
        uint8_t b = at[i];
        at[2 * i] = "0123456789abcdef"[b >> 4];
        at[2 * i + 1] = "0123456789abcdef"[b & 15];
    }
    for (size_t i = 0; i < 2 * length; i++) masked[PASSKEY_HEX][i] = at[i] ^ VB_MASK;
    return at + 2 * length;
}

/* `text` at `at`, each '@' and its digit (then ':' and ';') standing for that kind's secret. */
static size_t fill(uint8_t *to, const char *text) {
    char *at = (char *)to;
    for (const char *t = text; *t; t++) {
        if (*t == '@') at = put_secret(at, *++t - '0');
        else *at++ = *t;
    }
    return at - (char *)to;
}

#define NEWER_ENTRY                                                                                   \
    "{\"id\":\"a\",\"host\":\"shop.com\",\"username\":\"bob\",\"password\":\"@0\",\"notes\":\"@2\"," \
    "\"quick\":false,\"created_at\":5,\"updated_at\":20,"                                             \
    "\"file\":{\"label\":\"l\",\"name\":\"n\",\"mime\":\"m\",\"size\":1,\"blob\":\"b\",\"key\":\"@7\",\"folder\":\"\"}," \
    "\"totp\":{\"secret\":\"@4\",\"issuer\":\"Shop\",\"account\":\"bob\",\"digits\":6,\"period\":30}," \
    "\"passkey\":{\"rp_id\":\"shop.com\",\"credential_id\":\"01\",\"user_handle\":\"02\",\"user_name\":\"bob\"," \
    "\"private_key\":\"@8\",\"created_at\":1},"                                                       \
    "\"password_history\":[{\"password\":\"@5\",\"replaced_at\":4}],"                                 \
    "\"item\":{\"kind\":\"card\",\"title\":\"@:\",\"fields\":{\"@;\":\"1\",\"number\":\"@6\"}},\"note_line\":\"@3\"}"
#define OLDER_ENTRY                                                                                \
    "{\"id\":\"a\",\"host\":\"shop.com\",\"username\":\"bob\",\"password\":\"@1\",\"notes\":\"\"," \
    "\"quick\":false,\"created_at\":5,\"updated_at\":10}"
/* Two of one date: which item stays is told by comparing them, name by name. */
#define TIED_ENTRY(last)                                                                           \
    "{\"id\":\"a\",\"host\":\"\",\"username\":\"\",\"password\":\"\",\"notes\":\"\",\"quick\":false,\"updated_at\":20," \
    "\"item\":{\"kind\":\"card\",\"title\":\"t\",\"fields\":{\"@;a\":\"1\",\"@;b\":\"1\",\"@;c\":\"1\",\"@;d\":\"1\",\"@;e\":\"1\"," \
    "\"@;f\":\"1\",\"@;g\":\"1\",\"@;h\":\"" last "\"}}}"
/* A password written with an escape: the reader has to make a copy of it. */
#define ESCAPED_ENTRY                                                                              \
    "{\"id\":\"a\",\"host\":\"shop.com\",\"username\":\"bob\",\"password\":\"\\n@0\",\"notes\":\"\\t@2\"," \
    "\"quick\":false,\"updated_at\":20}"

/* count, then each entry with its length. */
static size_t list(uint8_t *to, const char *a, const char *b) {
    uint32_t n = b ? 2 : 1;
    memcpy(to, &n, 4);
    size_t at = 4;
    for (uint32_t i = 0; i < n; i++) {
        uint32_t len = fill(to + at + 4, i ? b : a);
        memcpy(to + at, &len, 4);
        at += 4 + len;
    }
    return at;
}

int main(int argc, char **argv) {
    void *lib = argc == 4 ? dlopen(argv[1], RTLD_NOW) : NULL;
    if (!lib) return 1;
    const char *op = argv[2];
    length = strtoul(argv[3], NULL, 10);
    one_fn entry = (one_fn)dlsym(lib, "vb_merge_entry");
    one_fn compact = (one_fn)dlsym(lib, "vb_merge_compact");
    one_fn versions = (one_fn)dlsym(lib, "vb_merge_versions");
    two_fn stamp = (two_fn)dlsym(lib, "vb_merge_stamp");
    two_fn stamped = (two_fn)dlsym(lib, "vb_merge_stamped");
    two_fn combine = (two_fn)dlsym(lib, "vb_merge_combine");
    if (!entry || !compact || !versions || !stamp || !stamped || !combine) return 2;
    static const uint8_t domains[] = "\1\0\0\0\10\0\0\0shop.com\10\0\0\0shop.com";
    size_t n = 0, m = 0;
    int32_t r;
    if (!strcmp(op, "control")) {
        n = fill(in, NEWER_ENTRY);
        r = entry(in, n, out, CAP);
        memcpy(kept, strstr((char *)in, "\"password\":\"") + 12, length);
    } else if (!strcmp(op, "entry")) {
        n = fill(in, NEWER_ENTRY);
        r = entry(in, n, out, CAP);
    } else if (!strcmp(op, "escaped")) {
        n = fill(in, ESCAPED_ENTRY);
        r = entry(in, n, out, CAP);
    } else if (!strcmp(op, "refused")) {
        n = fill(in, NEWER_ENTRY "x");
        r = entry(in, n, out, CAP);
    } else if (!strcmp(op, "refused_late")) {
        /* Its last member is of the wrong type: all the rest has been read. */
        char late[] = NEWER_ENTRY ",\"stamps\":7}";
        char *end = strstr(late, "},\"stamps");
        memmove(end, end + 1, strlen(end));
        n = fill(in, late);
        r = entry(in, n, out, CAP);
    } else if (!strcmp(op, "small")) {
        n = fill(in, NEWER_ENTRY);
        r = entry(in, n, out, 10);
    } else if (!strcmp(op, "stamp")) {
        n = fill(in, NEWER_ENTRY);
        r = stamp(in, n, (const uint8_t *)"password", 8, out, CAP);
    } else if (!strcmp(op, "compact")) {
        n = fill(in, NEWER_ENTRY);
        r = compact(in, n, out, CAP);
    } else if (!strcmp(op, "stamped")) {
        n = fill(in, NEWER_ENTRY);
        m = fill(second, OLDER_ENTRY);
        r = stamped(in, n, second, m, out, CAP);
    } else if (!strcmp(op, "versions")) {
        n = list(in, NEWER_ENTRY, OLDER_ENTRY);
        r = versions(in, n, out, CAP);
    } else if (!strcmp(op, "many")) {
        /* More versions than a list starts with room for, each with a password
         * of its own (the secret and a letter), so that the history grows. */
        char older[] = OLDER_ENTRY;
        char *end = strstr(older, "@1") + 2;
        static char with[sizeof OLDER_ENTRY + 1];
        uint32_t count = 40;
        memcpy(in, &count, 4);
        n = 4;
        for (uint32_t i = 0; i < count; i++) {
            snprintf(with, sizeof with, "%.*s%c%s", (int)(end - older), older, 'A' + (int)(i % 9), end);
            uint32_t len = fill(in + n + 4, i ? with : NEWER_ENTRY);
            memcpy(in + n, &len, 4);
            n += 4 + len;
        }
        r = versions(in, n, out, CAP);
    } else if (!strcmp(op, "tied")) {
        n = list(in, TIED_ENTRY("1"), TIED_ENTRY("2"));
        r = versions(in, n, out, CAP);
    } else if (!strcmp(op, "combine")) {
        n = list(in, NEWER_ENTRY, OLDER_ENTRY);
        r = combine(in, n, domains, sizeof domains - 1, out, CAP);
    } else {
        return 3;
    }
    memset_s(in, CAP, 0, CAP);
    memset_s(second, CAP, 0, CAP);
    memset_s(out, CAP, 0, CAP);
    printf("%d", r);
    for (int k = 0; k < KINDS; k++) {
        int used = 0;
        size_t len = k == PASSKEY_HEX ? 2 * length : length;
        for (size_t i = 0; i < len; i++) used |= masked[k][i];
        if (!used) continue;
        vb_needles_clear();
        vb_needles_of_masked(masked[k], len);
        int heap, stack;
        vb_scan(vb_match_needles, &heap, &stack);
        printf(" %s %d %d", NAMES[k], heap, stack);
    }
    printf("\n");
}
