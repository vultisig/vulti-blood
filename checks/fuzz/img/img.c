/* Pictures: FZ=<target> ./img [libFuzzer's options] corpus/<target>.
 * image  any picture     jpeg webp gif  the same, each with a corpus of its own     png  the same, its checksums made right, so that what is behind them is read
 * photo  the app's way: size, upright, stripped     board  Windows' clipboard and its lines of text
 * rows  a picture made smaller while it is read, beside the mean of the whole one (a toolkit with reduce.blood)
 * cut  a JPEG broken off at two places, beside the whole one (a toolkit with jpeg/entropy/cut.blood); FZ_EVERY=1 FZ=cut ./img a.jpg: at every place
 * FZ_PICTURES=<folder>: keeps each input and what Blood made of it, for compare.py. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <zlib.h>
int32_t fz_image(const uint8_t *, size_t, uint8_t *, size_t); int32_t fz_photo(const uint8_t *, size_t); int32_t fz_board(const uint8_t *, size_t);
int32_t fz_rows(const uint8_t *, size_t); int32_t fz_cut(const uint8_t *, size_t);
int32_t blood_last_trap_code(void); const char *blood_last_trap_msg(void);
static uint8_t out[8 + (4 << 20)];
static int count;
static void keep(const uint8_t *d, size_t n) {
    const char *to = getenv("FZ_PICTURES"); if (!to) return;
    char f[600]; snprintf(f, sizeof f, "%s/%05d", to, count++); FILE *o = fopen(f, "wb"); fwrite(d, 1, n, o); fclose(o);
    uint32_t s[2]; memcpy(s, out, 8); strcat(f, ".rgba"); o = fopen(f, "wb"); fwrite(out, 1, s[0] ? 8 + 4ull * s[0] * s[1] : 0, o); fclose(o);
}
static int32_t image(const uint8_t *d, size_t n) { memset(out, 0, 8); int32_t r = fz_image(d, n, out, sizeof out); keep(d, n); return r; }
static uint32_t be(const uint8_t *p) { return (uint32_t)p[0] << 24 | p[1] << 16 | p[2] << 8 | p[3]; }
static uint8_t *summed(const uint8_t *d, size_t n, size_t from) {
    uint8_t *p = malloc(n ? n : 1); memcpy(p, d, n);
    if (n > from + 8 && p[from] == 0x89 && p[from + 1] == 'P') for (size_t i = from + 8; i + 12 <= n;) { size_t l = be(p + i); if (l > n - i - 12) break; uint32_t c = crc32(0, p + i + 4, l + 4); for (int k = 0; k < 4; k++) p[i + 8 + l + k] = c >> (24 - 8 * k); i += 12 + l; }
    return p;
}
static int32_t png(const uint8_t *d, size_t n) { uint8_t *p = summed(d, n, 0); int32_t r = image(p, n); free(p); return r; }
#ifdef LARGE
static int32_t rows(const uint8_t *d, size_t n) { uint8_t *p = summed(d, n, 4); int32_t r = fz_rows(p, n); free(p); return r; }
#endif
#ifdef CUT
// FZ_EVERY=1: a JPEG as it is, broken off at each place and at each scale.
static int32_t cut(const uint8_t *d, size_t n) {
    if (!getenv("FZ_EVERY")) return fz_cut(d, n);
    uint8_t *p = malloc(n + 5); memcpy(p + 5, d, n); int32_t r = 1;
    for (size_t i = 0; i <= n && r == 1 && n < 65535; i++) for (int s = 0; s < 4 && r == 1; s++) {
        size_t j = i < n ? i + 1 : n; uint8_t h[5] = {s, i, i >> 8, j, j >> 8}; memcpy(p, h, 5); r = fz_cut(p, n + 5);
        if (r != 1 || blood_last_trap_code()) { fprintf(stderr, "broken off at %zu, scale %d\n", i, 1 << s); break; }
    }
    free(p); return r;
}
#endif
static const struct { const char *name; int32_t (*call)(const uint8_t *, size_t); } T[] = {{"image", image}, {"png", png}, {"jpeg", image}, {"webp", image}, {"gif", image}, {"photo", fz_photo}, {"board", fz_board},
#ifdef LARGE
    {"rows", rows},
#endif
#ifdef CUT
    {"cut", cut},
#endif
};
static int at = -1;
int LLVMFuzzerInitialize(int *argc, char ***argv) {
    (void)argc; (void)argv; const char *want = getenv("FZ");
    for (unsigned i = 0; i < sizeof T / sizeof *T; i++) if (want && !strcmp(want, T[i].name)) at = i;
    if (at < 0) { fprintf(stderr, "FZ=<target>:\n"); for (unsigned i = 0; i < sizeof T / sizeof *T; i++) fprintf(stderr, "  %s\n", T[i].name); exit(2); }
    return 0;
}
int LLVMFuzzerTestOneInput(const uint8_t *d, size_t n) {
    uint8_t *own = malloc(n ? n : 1); memcpy(own, d, n);
    int32_t r = T[at].call(own, n); int trap = blood_last_trap_code(); free(own);
    if (r != 1 || trap) { fprintf(stderr, "FINDING %s: %s %d %s\n", T[at].name, trap ? "trap" : "promise", trap ? trap : r, trap ? blood_last_trap_msg() : ""); abort(); }
    return 0;
}
