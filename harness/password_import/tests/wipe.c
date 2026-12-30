/* For wipe.rs: imports with a made-up secret in every text that can hold one,
 * through the calls of ../../../seam/password_import.h, each case in a run of its
 * own; then this program wipes its buffers and looks through all the memory it
 * can write. argv: the library; the case, or "control" (one copy left on
 * purpose); the letters in the secret. Prints the call's result, then the
 * places off the stack that hold eight bytes in a row of the secret, and on it. */
#define __STDC_WANT_LIB_EXT1__ 1
#include "vb_scan.h"
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define CAP (1 << 20)
#define ROWS 60
static uint8_t a[CAP], b[CAP], c[CAP], out[CAP], kept[128], masked[128];
static size_t length;
typedef struct { uint8_t *p; size_t n; } F;

/* In small letters, so that what is made of an address is the secret too. */
static void secret(char *at) {
    vb_secret(at, length, 1);
    for (size_t k = 0; k < length; k++) {
        if (at[k] >= 'A' && at[k] <= 'Z') at[k] += 32;
        masked[k] = at[k] ^ VB_MASK;
    }
}
/* `text`, each '@' the secret, '%' an at sign and '#' a number of its own. */
static void raw(F *f, const char *text, int i) {
    for (; *text; text++) {
        if (*text == '@') {
            secret((char *)f->p + f->n);
            f->n += length;
        } else if (*text == '#') {
            f->p[f->n++] = 'a' + i / 26, f->p[f->n++] = 'a' + i % 26;
        } else f->p[f->n++] = *text == '%' ? '@' : *text;
    }
}
static void u32(F *f, uint32_t v) { memcpy(f->p + f->n, &v, 4); f->n += 4; }
static void text(F *f, const char *t, int i) {
    size_t at = f->n;
    f->n += 4;
    raw(f, t, i);
    uint32_t len = f->n - at - 4;
    memcpy(f->p + at, &len, 4);
}
static void some(F *f, const char *t, int i) { f->p[f->n++] = 1; text(f, t, i); }

/* `n` rows: each its own login (`#`), or all one. */
static void rows(F *f, int n, int alike, const char *password) {
    u32(f, n);
    for (int i = 0; i < n; i++) {
        int k = alike ? 0 : i;
        text(f, "T@", k), text(f, "https://me:@%bank.com/#", k), text(f, "İİİİİİİİİİİİU@#", k), text(f, password, k);
        text(f, " note @ ", k), text(f, "KEY@\nsecond @", k);
    }
}
static void answers(F *f, int n) {
    u32(f, n);
    for (int i = 0; i < n; i++) some(f, "bank.com", 0), u32(f, 2), some(f, "KEY@", 0), f->p[f->n++] = 0;
}
static void logins(F *f, int n, const char *password) {
    u32(f, n);
    for (int i = 0; i < n; i++) {
        text(f, "bank.com", i), some(f, "bank.com", i), text(f, "İİİİİİİİİİİİU@#", i), text(f, password, i);
        text(f, " note @ \nsecond @", i), text(f, "KEY@", i);
    }
}

typedef int32_t (*one_fn)(const uint8_t *, size_t, uint8_t *, size_t);
typedef int32_t (*two_fn)(const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);
typedef int32_t (*plan_fn)(const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t, uint64_t, const uint8_t *, size_t, uint8_t *, size_t);

int main(int argc, char **argv) {
    void *lib = argc == 4 ? dlopen(argv[1], RTLD_NOW) : NULL;
    if (!lib) return 1;
    const char *op = argv[2];
    length = strtoul(argv[3], NULL, 10);
    one_fn read = (one_fn)dlsym(lib, "vb_password_import_read"), ask = (one_fn)dlsym(lib, "vb_password_import_ask");
    two_fn not_in = (two_fn)dlsym(lib, "vb_password_import_not_in");
    plan_fn plan = (plan_fn)dlsym(lib, "vb_password_import_plan"), new_login = (plan_fn)dlsym(lib, "vb_password_import_new_login");
    if (!read || !ask || !not_in || !plan || !new_login) return 2;
    static const uint8_t random[16 * ROWS];
    F x = {a, 0}, y = {b, 0}, z = {c, 0};
    int32_t r;
#define IS(s) (!strcmp(op, s))
#define READ() read(a, x.n, out, CAP)
#define PLAN(room) plan(a, x.n, b, y.n, c, z.n, 7, random, sizeof random, out, room)
    if (IS("control")) {
        raw(&x, "url,password\nbank.com,@\n", 0);
        r = READ();
        secret((char *)kept);
    } else if (IS("read") || IS("read_small")) {
        raw(&x, "title,url,username,password,notes,otp,username2\n", 0);
        for (int i = 0; i < ROWS; i++) raw(&x, "T@,https://me:@%a.com,U@,\"@\"\"@\",\"n @\n\",\"KEY@\n@\",also @\n", i);
        r = IS("read") ? READ() : read(a, x.n, out, 100);
    } else if (IS("read_keeper")) {
        for (int i = 0; i < ROWS; i++) raw(&x, "F,T@,U@,@,a.com,n @,,PIN @,@,tfc:keeper,KEY@\n", i);
        r = READ();
    } else if (IS("read_no_columns")) {
        raw(&x, "one @,@\nx,\"@\"\"@\"\n", 0);
        r = READ();
    } else if (IS("read_empty")) { /* never a row, but a quote that is never closed is one */
        raw(&x, "@\"@", 0);
        r = READ();
    } else if (IS("read_not_text")) {
        raw(&x, "url,password\na.com,@", 0);
        a[x.n++] = 0xff;
        r = READ();
    } else if (IS("ask") || IS("ask_small")) {
        rows(&x, ROWS, 0, "@");
        r = ask(a, x.n, out, IS("ask") ? CAP : 100);
    } else if (IS("ask_cut")) {
        rows(&x, ROWS, 0, "@");
        r = ask(a, x.n - 1, out, CAP);
    } else if (IS("ask_long")) {
        rows(&x, ROWS, 0, "@");
        r = ask(a, x.n + 1, out, CAP);
    } else if (IS("plan") || IS("plan_small") || IS("plan_notes") || IS("plan_known") || IS("plan_known_notes") || IS("plan_repeated")) {
        const char *password = strstr(op, "notes") ? "" : "@";
        rows(&x, ROWS, IS("plan_repeated"), password), answers(&y, ROWS);
        logins(&z, strstr(op, "known") ? ROWS : 0, password);
        if (IS("plan_repeated")) z.n = 0, logins(&z, ROWS, "other @");
        r = PLAN(IS("plan_small") ? 100 : CAP);
        /* The counts, so that each case is what it says. */
        uint32_t known, twice;
        memcpy(&known, out + 1, 4), memcpy(&twice, out + 9, 4);
        if (r > 0 && (known != (strstr(op, "known") ? ROWS : 0) || twice != (IS("plan_repeated") ? ROWS - 1 : 0))) return 4;
    } else if (IS("plan_vault_twice")) {
        /* A vault with one login twice. */
        rows(&x, 1, 0, "@"), answers(&y, 1), u32(&z, 0);
        z.n = 0, u32(&z, 2);
        for (int i = 0; i < 2; i++) text(&z, "bank.com", 0), some(&z, "bank.com", 0), text(&z, "V@", 0), text(&z, "@", 0), text(&z, "@", 0), text(&z, "@", 0);
        r = PLAN(CAP);
    } else if (IS("plan_cut_answers") || IS("plan_long_answers")) {
        rows(&x, ROWS, 0, "@"), answers(&y, ROWS), logins(&z, 1, "@");
        y.n += IS("plan_long_answers") ? 1 : -1;
        r = PLAN(CAP);
    } else if (IS("plan_cut_logins") || IS("plan_long_logins")) {
        rows(&x, ROWS, 0, "@"), answers(&y, ROWS), logins(&z, ROWS, "@");
        z.n += IS("plan_long_logins") ? 1 : -1;
        r = PLAN(CAP);
    } else if (IS("not_in") || IS("not_in_notes")) {
        const char *password = strstr(op, "notes") ? "" : "@";
        logins(&x, ROWS / 2, password), logins(&y, ROWS, password);
        r = not_in(a, x.n, b, y.n, out, CAP);
    } else if (IS("new_login") || IS("new_login_small") || IS("new_login_refused")) {
        raw(&x, "https://İİİİİİİİİİİİme:@%www.bank.com/@", 0), some(&y, "www.bank.com", 0), raw(&z, " İİİU@ ", 0);
        r = new_login(a, x.n, b, y.n, c, z.n, 7, random, IS("new_login_refused") ? 3 : 16, out, IS("new_login_small") ? 10 : CAP);
    } else {
        return 3;
    }
    memset_s(a, CAP, 0, CAP), memset_s(b, CAP, 0, CAP), memset_s(c, CAP, 0, CAP), memset_s(out, CAP, 0, CAP);
    printf("%d", r);
    vb_needles_of_masked(masked, length);
    int heap, stack;
    vb_scan(vb_match_needles, &heap, &stack);
    printf(" %d %d\n", heap, stack);
}
