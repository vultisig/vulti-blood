/* na: the notes' Markdown at OLD; nb: as it is here. The look, the title and the cursor are the same, and every edit; a selection ends inside the text. An input: two bytes for the place, one for the length, one for where the cursor was; the text. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
int64_t na_looks(const uint8_t *, size_t, uint8_t *, size_t), nb_looks(const uint8_t *, size_t, uint8_t *, size_t);
int64_t na_edits(const uint8_t *, size_t, uint64_t, uint64_t, uint64_t, uint8_t *, size_t), nb_edits(const uint8_t *, size_t, uint64_t, uint64_t, uint64_t, uint8_t *, size_t);
int64_t na_title(const uint8_t *, size_t, uint8_t *, size_t), nb_title(const uint8_t *, size_t, uint8_t *, size_t);
int32_t rt_na_last_trap_code(void), rt_nb_last_trap_code(void);
static uint8_t a[1 << 22], b[1 << 22];
static void stop(const char *why) { fprintf(stderr, "FINDING note: %s\n", why); abort(); }
static uint64_t at(const uint8_t *p) { uint64_t v; memcpy(&v, p, 8); return v; }
static unsigned long clamped;
static void said(void) { fprintf(stderr, "selections of another length: %lu\n", clamped); }
int LLVMFuzzerInitialize(int *argc, char ***argv) { (void)argc; (void)argv; atexit(said); return 0; }
int LLVMFuzzerTestOneInput(const uint8_t *d, size_t n) {
    if (n < 4) return 0;
    uint8_t *own = malloc(n - 4 + 1); memcpy(own, d + 4, n - 4); size_t m = n - 4;
    int64_t x = na_looks(own, m, a, sizeof a), y = nb_looks(own, m, b, sizeof b);
    if (rt_nb_last_trap_code()) stop("trap");
    if (x != y || (x > 0 && memcmp(a, b, x))) stop("another look");
    x = na_title(own, m, a, sizeof a); y = nb_title(own, m, b, sizeof b);
    if (rt_nb_last_trap_code()) stop("trap");
    if (x != y || (x > 0 && memcmp(a, b, x))) stop("another title");
    uint64_t place = d[0] | d[1] << 8;
    x = na_edits(own, m, place, d[2] % 64, d[3], a, sizeof a); y = nb_edits(own, m, place, d[2] % 64, d[3], b, sizeof b); free(own);
    if (rt_nb_last_trap_code()) stop("trap");
    if (x != y) stop("another edit");
    uint64_t len = at(a); if (len != at(b) || at(a + 8) != at(b + 8)) stop("another cursor");
    for (int64_t i = 16; i < x;) {
        uint64_t is = at(a + i); if (is != at(b + i)) stop("an edit or none"); i += 8; if (!is) continue;
        if (memcmp(a + i, b + i, 24) || at(a + i + 32) != at(b + i + 32)) stop("another edit");
        uint64_t w = at(a + i + 32), after = len - at(a + i + 8) + w, sel = at(b + i + 16), old = at(a + i + 24), new = at(b + i + 24);
        if (sel + new > after) stop("a selection past the end");
        if (old != new) { if (new > old || sel != at(b + i)) stop("another selection"); if (sel + old > after) clamped++; }
        if (memcmp(a + i + 40, b + i + 40, 2 * w)) stop("another text"); i += 40 + 2 * w;
    }
    return 0;
}
