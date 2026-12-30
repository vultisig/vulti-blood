/* For ../tests/wipe_all.rs: files of many codes, links and vaults with a made-up
 * secret wherever one can stand, through the calls of ../../../seam/code_import.h,
 * each case in a run of its own; then this program wipes its buffers and looks
 * through all the memory it can write. argv: the library; the case, or "control"
 * (one copy left on purpose); the letters in the secret, 16 (such a text lies in
 * the value itself, if nothing is done about it) or 40. Prints the call's
 * result, then the places off the stack that hold eight letters in a row of the
 * secret, in either case, or eight of its bytes; and those on it. */
#define __STDC_WANT_LIB_EXT1__ 1
#include "vb_scan.h"
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define CAP (1 << 20)
#define MANY 60
static uint8_t a[CAP], b[CAP], c[CAP], out[CAP], kept[128], upper[128], lower[128], raw[128];
static size_t length;
typedef struct { uint8_t *p; size_t n; } F;

/* Base32 letters. */
static void secret(char *at) {
    vb_secret(at, length, 1);
    for (size_t k = 0; k < length; k++) {
        if (at[k] >= 'a' && at[k] <= 'z') at[k] -= 32;
        if (at[k] > '7' && at[k] <= '9') at[k] -= 6;
        upper[k] = at[k] ^ VB_MASK;
        lower[k] = (at[k] >= 'A' ? at[k] + 32 : at[k]) ^ VB_MASK;
    }
}
/* The bytes the letters stand for. */
static size_t bytes(uint8_t *to) {
    char s[128];
    secret(s);
    unsigned acc = 0, held = 0;
    size_t n = 0;
    for (size_t k = 0; k < length; k++) {
        acc = acc << 5 | (unsigned)(s[k] >= 'A' ? s[k] - 'A' : s[k] - '2' + 26), held += 5;
        if (held >= 8) held -= 8, raw[n] = (uint8_t)(acc >> held) ^ VB_MASK, to[n] = raw[n] ^ VB_MASK, n++;
    }
    memset_s(s, sizeof s, 0, sizeof s);
    return n;
}
/* `text`: each '@' the secret, '#' two letters of its own. */
static void put(F *f, const char *text, int i) {
    for (; *text; text++) {
        if (*text == '@') secret((char *)f->p + f->n), f->n += length;
        else if (*text == '#') f->p[f->n++] = 'A' + i / 26, f->p[f->n++] = 'A' + i % 26;
        else f->p[f->n++] = *text;
    }
}
static void many(F *f, int n, const char *text) { for (int i = 0; i < n; i++) put(f, text, i); }
static void list(F *f, const char *head, int n, const char *text, const char *tail) {
    put(f, head, 0);
    for (int i = 0; i < n; i++) { if (i) put(f, ",", 0); put(f, text, i); }
    put(f, tail, 0);
}
static void u32(F *f, uint32_t v) { memcpy(f->p + f->n, &v, 4); f->n += 4; }
static void str(F *f, const char *t, int i) {
    size_t at = f->n;
    f->n += 4;
    put(f, t, i);
    uint32_t len = f->n - at - 4;
    memcpy(f->p + at, &len, 4);
}
/* A transfer code of `n` codes; `name` of each, and its kind (1 a counter's,
 * which is skipped, 2 the usual). */
static void transfer(F *f, int n, const char *name, uint8_t kind) {
    static uint8_t p[1 << 16];
    size_t at = 0;
    for (int i = 0; i < n; i++) {
        uint8_t one[256];
        F m = {one, 0};
        size_t k = bytes(one + 2);
        one[0] = 0x0a, one[1] = (uint8_t)(k + 1), one[2 + k] = (uint8_t)i, m.n = 3 + k;
        one[m.n++] = 0x12;
        size_t len = m.n++;
        put(&m, name, i), one[len] = (uint8_t)(m.n - len - 1);
        one[m.n++] = 0x30, one[m.n++] = kind;
        p[at++] = 0x0a;
        if (m.n > 127) p[at++] = (uint8_t)(m.n | 128), p[at++] = (uint8_t)(m.n >> 7); else p[at++] = (uint8_t)m.n;
        memcpy(p + at, one, m.n), at += m.n;
        memset_s(one, sizeof one, 0, sizeof one);
    }
    static const char set[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
    put(f, "otpauth-migration://offline?data=", 0);
    for (size_t i = 0; i < at; i += 3) {
        size_t left = at - i;
        unsigned v = p[i] << 16 | (left > 1 ? p[i + 1] << 8 : 0) | (left > 2 ? p[i + 2] : 0);
        for (size_t k = 0; k < (left > 2 ? 4 : left + 1); k++) f->p[f->n++] = set[v >> (18 - 6 * k) & 63];
    }
    memset_s(p, sizeof p, 0, sizeof p);
}

typedef int32_t (*one_fn)(const uint8_t *, size_t, uint8_t *, size_t);
typedef int32_t (*plan_fn)(const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);

int main(int argc, char **argv) {
    void *lib = argc == 4 ? dlopen(argv[1], RTLD_NOW) : NULL;
    if (!lib) return 1;
    const char *op = argv[2];
    length = strtoul(argv[3], NULL, 10);
    one_fn export = (one_fn)dlsym(lib, "vb_code_import_export"), migration = (one_fn)dlsym(lib, "vb_code_import_migration");
    plan_fn plan = (plan_fn)dlsym(lib, "vb_code_import_plan");
    if (!export || !migration || !plan) return 2;
    F x = {a, 0}, y = {b, 0}, z = {c, 0};
    int32_t r;
    secret((char *)kept), bytes(kept + 64), memset_s(kept, sizeof kept, 0, sizeof kept);
#define IS(s) (!strcmp(op, s))
#define READ() export(a, x.n, out, CAP)
    if (IS("control")) {
        put(&x, "otpauth://totp/a?secret=@", 0), r = READ();
        secret((char *)kept);
    } else if (IS("links")) {
        many(&x, MANY, "otpauth://totp/Shop:bob?secret=@#\n"), r = READ();
    } else if (IS("links_small")) {
        many(&x, MANY, "otpauth://totp/Shop:bob?secret=@#\n"), r = export(a, x.n, out, 100);
    } else if (IS("links_twice")) { /* what stays moves up */
        for (int i = 0; i < MANY; i++) put(&x, "otpauth://totp/Shop:bob?secret=@#\n", i / 2);
        r = READ();
    } else if (IS("link_settings")) {
        for (int i = 0; i < 5; i++) {
            static const char *key[] = {"algorithm", "digits", "period", "encoder", "secret"};
            char t[200];
            snprintf(t, sizeof t, "otpauth://totp/bob?%s=@\notpauth://totp/bob?%s=@&%s=6\notpauth://totp/bob?%s=6&%s=@\n", key[i], key[i], key[i], key[i], key[i]);
            put(&x, t, 0);
        }
        put(&x, "otpauth://@/bob?secret=MY\notpauth://totp/bob?secret=MY&issuer=%20@&issuer=B\n", 0);
        r = READ();
    } else if (IS("link_names")) { /* the label's issuer is not the one taken */
        many(&x, MANY, "otpauth://totp/secret=@:bob%20secret=@?secret=MY&issuer=B&digits=9\n"), r = READ();
    } else if (IS("link_label")) { /* one of each, so that no later block lies on what is left */
        put(&x, "otpauth://totp/secret=@:bob?secret=MY&issuer=B", 0), r = READ();
    } else if (IS("link_replaced")) {
        put(&x, "otpauth://totp/bob?secret=MY&algorithm=@@@&algorithm=1", 0), r = READ();
    } else if (IS("link_not_text")) {
        many(&x, MANY, "otpauth://totp/%ffsecret=@%ffsecret=@?secret=MY&digits=9&algorithm=%ff@@\n"), r = READ();
    } else if (IS("aegis")) {
        list(&x, "{\"header\":{},\"db\":{\"entries\":[", MANY, "{\"type\":\"totp\",\"name\":\"bob\",\"info\":{\"secret\":\" @# \"}}", "]}}"), r = READ();
    } else if (IS("aegis_settings")) {
        list(&x, "{\"header\":{},\"db\":{\"entries\":[", 9,
             "{\"type\":\"@\",\"info\":{\"secret\":\"MY\"}},{\"type\":\"totp\",\"info\":{\"secret\":\"MY\",\"algo\":\"@\",\"digits\":\"@\",\"period\":\" @\"}}", "]}}"), r = READ();
    } else if (IS("two_fas")) {
        list(&x, "{\"services\":[", MANY, "{\"name\":\"Shop\",\"secret\":\"@#\",\"otp\":{\"tokenType\":\"TOTP\"}}", "]}"), r = READ();
    } else if (IS("two_fas_settings")) {
        list(&x, "{\"services\":[", 9,
             "{\"name\":\"secret=@\",\"secret\":\"MY\",\"otp\":{\"label\":\"secret=@:secret=@\",\"tokenType\":\"@\",\"algorithm\":\"@\",\"digits\":\"@\",\"period\":\"@\"}}", "]}"), r = READ();
    } else if (IS("encrypted")) {
        put(&x, "{\"services\":[],\"reference\":\"@\"}", 0), r = READ();
    } else if (IS("ente")) {
        put(&x, "{\"encryptedData\":\"@\",\"kdfParams\":\"@\"}", 0), r = READ();
    } else if (IS("transfer")) {
        transfer(&x, MANY, "Shop:bob", 2), r = migration(a, x.n, out, CAP);
    } else if (IS("transfer_file")) {
        transfer(&x, MANY, "Shop:bob", 2), put(&x, "\n", 0), transfer(&x, 9, "B:x", 2), r = READ();
    } else if (IS("transfer_names")) {
        transfer(&x, 9, "secret=@:secret=@", 1), r = migration(a, x.n, out, CAP);
    } else if (IS("transfer_cut")) {
        transfer(&x, MANY, "Shop:bob", 2), r = migration(a, x.n - 2, out, CAP);
    } else if (!strncmp(op, "plan", 4)) {
        list(&x, "[", MANY, "{\"id\":\"a\",\"host\":\"shop.com\",\"username\":\"\",\"password\":\"\",\"notes\":\"\",\"quick\":true,\"updated_at\":1,"
             "\"totp\":{\"secret\":\"@#\",\"issuer\":\"\",\"account\":\"\",\"digits\":6,\"period\":30}}", "]");
        u32(&y, MANY);
        for (int i = 0; i < MANY; i++) y.p[y.n++] = 1, str(&y, "shop.com", 0);
        u32(&y, MANY);
        for (int i = 0; i < MANY; i++) y.p[y.n++] = 0;
        u32(&z, MANY);
        for (int i = 0; i < MANY; i++) {
            static const uint8_t tail[9] = {6, 30};
            str(&z, "@#", i), str(&z, "Shop", 0), str(&z, "bob", 0);
            memcpy(z.p + z.n, tail, sizeof tail), z.n += sizeof tail;
        }
        size_t n = IS("plan") ? z.n : IS("plan_cut") ? z.n - 1 : IS("plan_cut_names") ? z.n - 12 : z.n + 1;
        r = plan(a, x.n, b, y.n, c, n, out, CAP);
    } else {
        return 3;
    }
    memset_s(a, CAP, 0, CAP), memset_s(b, CAP, 0, CAP), memset_s(c, CAP, 0, CAP), memset_s(out, CAP, 0, CAP);
    printf("%d", r);
    vb_needles_of_masked(upper, length);
    vb_needles_of_masked(lower, length);
    vb_needles_of_masked(raw, length * 5 / 8);
    int heap, stack;
    vb_scan(vb_match_needles, &heap, &stack);
    printf(" %d %d\n", heap, stack);
}
