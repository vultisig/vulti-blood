/* For wipe.rs: a list with a made-up secret in what the Rust wipes of it,
 * through the calls of ../../../seam/list_model.h that take a list, each case in a
 * run of its own; then this program wipes its buffers and looks through all the
 * memory it can write. argv: the library; the case, or "control" (one copy left
 * on purpose); the letters in the secret. Prints the call's result, then the
 * places off the stack that hold eight bytes in a row of the secret, and on it.
 *
 * An answer's own texts the Rust does not wipe (headings, sites, folders, ways of
 * 2FA): where a case has one, the secret is not in the field it comes from. */
#define __STDC_WANT_LIB_EXT1__ 1
#include "vb_scan.h"
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define CAP (1 << 20)
#define ROWS 60
static uint8_t a[CAP], b[CAP], c[CAP], d[CAP], out[CAP], kept[128], masked[128];
static size_t length;
typedef struct { uint8_t *p; size_t n; } F;

/* In small letters, so that what texts are compared by is the secret too. */
static void secret(char *at) {
    vb_secret(at, length, 1);
    for (size_t k = 0; k < length; k++) {
        if (at[k] >= 'A' && at[k] <= 'Z') at[k] += 32;
        masked[k] = at[k] ^ VB_MASK;
    }
}
/* `text`, each '@' the secret and '#' a number of its own. */
static void raw(F *f, const char *text, int i) {
    for (; *text; text++) {
        if (*text == '@') secret((char *)f->p + f->n), f->n += length;
        else if (*text == '#') f->p[f->n++] = 'a' + i / 26, f->p[f->n++] = 'a' + i % 26;
        else f->p[f->n++] = *text;
    }
}
static void u8(F *f, uint8_t v) { f->p[f->n++] = v; }
static void u32(F *f, uint32_t v) { memcpy(f->p + f->n, &v, 4); f->n += 4; }
static void u64(F *f, uint64_t v) { memcpy(f->p + f->n, &v, 8); f->n += 8; }
static void text(F *f, const char *t, int i) {
    size_t at = f->n;
    f->n += 4;
    raw(f, t, i);
    uint32_t len = f->n - at - 4;
    memcpy(f->p + at, &len, 4);
}

/* Logins, files and notes in turn. `plain`: the fields without the secret, of
 * h host, u username, l label, s second factor, f folder. */
static void list(F *f, const char *plain) {
#define HAS(k, with, without) (strchr(plain, k) ? without : with)
    u32(f, ROWS);
    for (int i = 0; i < ROWS; i++) {
        int file = i % 3 == 1, item = i % 3 == 2;
        u8(f, file ? 16 : item ? 32 : 9), u64(f, i), u64(f, i), u64(f, 0);
        text(f, "id@#", i), text(f, file || item ? "" : HAS('h', "@_#.x", "h#.com"), i), text(f, "", 0);
        text(f, HAS('u', "İİİİİİİİİİİİU@#", "me"), i), text(f, HAS('l', "L@#", "work"), i);
        if (file) text(f, "İİİİİİİİİİİİLabel @ #", i), text(f, "name @.pdf", i), text(f, HAS('f', "in @", "in"), i);
        else if (item) {
            text(f, "note", i), u8(f, 1), text(f, "Title @ #", i), text(f, "Title @ #", i), u8(f, 0);
            text(f, HAS('f', "in @", "in"), i), text(f, "text @", i), text(f, "İİİİİİİİİİİİnotes @", i);
        } else text(f, "sms", i), text(f, HAS('s', "to @ 12345", "12345"), i);
    }
    u32(f, 0);
}
static void ask(F *f, const char *query, int sort) {
    text(f, query, 0), u8(f, sort), u8(f, 8), u8(f, 0), u8(f, 0), u32(f, 0);
}

typedef int32_t (*one_fn)(const uint8_t *, size_t, uint8_t *, size_t);
typedef int32_t (*two_fn)(const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);
typedef int32_t (*three_fn)(const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);
typedef int32_t (*four_fn)(const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);

int main(int argc, char **argv) {
    void *lib = argc == 4 ? dlopen(argv[1], RTLD_NOW) : NULL;
    if (!lib) return 1;
    const char *op = argv[2];
    length = strtoul(argv[3], NULL, 10);
#define GET(type, name) type name = (type)dlsym(lib, "vb_list_model_" #name); if (!name) return 2
    GET(three_fn, view); GET(two_fn, factors); GET(four_fn, site); GET(two_fn, pick); GET(one_fn, passkeys);
    GET(two_fn, folders); GET(two_fn, files_in); GET(two_fn, count_in); GET(two_fn, files_found); GET(three_fn, moved);
    /* A search in a block that nothing after it asks for again. */
    static char wide[2000] = " @ ";
    memset(wide + 3, 'x', sizeof wide - 4);
    F l = {a, 0}, x = {b, 0}, y = {c, 0}, z = {d, 0};
    int32_t r;
#define IS(s) (!strcmp(op, s))
#define VIEW(room) (u8(&y, 0), view(a, l.n, b, x.n, c, y.n, out, room))
    if (IS("control")) {
        list(&l, "");
        r = passkeys(a, l.n, out, CAP);
        memcpy(kept, a + 33 + 2, length + 2); /* the first row's id */
    }
    else if (IS("view")) list(&l, ""), ask(&x, "", 1), r = VIEW(CAP);
    else if (IS("view_small")) list(&l, ""), ask(&x, "", 1), r = VIEW(50);
    else if (IS("view_name")) list(&l, "h"), ask(&x, "", 0), r = VIEW(CAP);
    else if (IS("view_label")) list(&l, "l"), ask(&x, "", 3), r = VIEW(CAP);
    else if (IS("view_username")) list(&l, "u"), ask(&x, "", 4), r = VIEW(CAP);
    else if (IS("view_search")) list(&l, ""), ask(&x, " @ ", 1), r = VIEW(CAP);
    else if (IS("view_search_long")) list(&l, ""), ask(&x, wide, 1), r = VIEW(CAP);
    else if (IS("files_found_long")) list(&l, ""), raw(&x, wide, 0), r = files_found(a, l.n, b, x.n, out, CAP);
    else if (IS("view_search_number")) list(&l, ""), ask(&x, "12 34", 1), r = VIEW(CAP);
    else if (IS("view_bad_ask")) list(&l, ""), ask(&x, "@", 9), r = VIEW(CAP);
    else if (IS("view_cut_ask")) list(&l, ""), ask(&x, "@", 1), x.n--, r = VIEW(CAP);
    else if (IS("factors")) list(&l, "s"), u8(&x, 0), r = factors(a, l.n, b, x.n, out, CAP);
    else if (IS("site")) list(&l, "h"), raw(&x, "haa.com", 0), u32(&z, 0), r = site(a, l.n, b, x.n, c, 0, d, z.n, out, CAP);
    else if (IS("pick")) list(&l, ""), u32(&x, 0), r = pick(a, l.n, b, x.n, out, CAP);
    else if (IS("passkeys")) list(&l, ""), r = passkeys(a, l.n, out, CAP);
    else if (IS("folders")) list(&l, "f"), u32(&x, 0), r = folders(a, l.n, b, x.n, out, CAP);
    else if (IS("files_in")) list(&l, ""), raw(&x, "in", 0), r = files_in(a, l.n, b, x.n, out, CAP);
    else if (IS("count_in")) list(&l, ""), raw(&x, "in", 0), r = count_in(a, l.n, b, x.n, out, CAP);
    else if (IS("files_found")) list(&l, ""), raw(&x, "@", 0), r = files_found(a, l.n, b, x.n, out, CAP);
    else if (IS("moved")) list(&l, "f"), raw(&x, "in", 0), raw(&y, "to", 0), r = moved(a, l.n, b, x.n, c, y.n, out, CAP);
    else if (IS("long")) list(&l, ""), r = passkeys(a, l.n + 1, out, CAP);
    else if (!strncmp(op, "cut", 3)) list(&l, ""), r = passkeys(a, l.n - strtoul(op + 3, NULL, 10), out, CAP);
    else return 3;
    memset_s(a, CAP, 0, CAP), memset_s(b, CAP, 0, CAP), memset_s(c, CAP, 0, CAP), memset_s(d, CAP, 0, CAP), memset_s(out, CAP, 0, CAP);
    printf("%d", r);
    vb_needles_of_masked(masked, length);
    int heap, stack;
    vb_scan(vb_match_needles, &heap, &stack);
    printf(" %d %d\n", heap, stack);
}
