/* The fuzzer of the packages in the place of others' (blood/pkg_*): FZ=<target> ./pkg [libFuzzer's options] corpus/<target>. Blood alone.
 *
 * pixels  a picture of any bytes, sizes that lie too      modules  black and white squares, magnified: what a camera sees of a code
 * round   a text drawn as a QR code, magnified, some of it spoilt, and read again: what is read has to be the text.
 *         Whether a code is read at all is ZXing's luck, clean ones too: compare.sh asks the original
 * qrtext pdftext mend  a code's bytes behind the picture    boxes letters group  the card reader's parts between its networks */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
int64_t vb_zxing_read(uint64_t, const uint8_t *, size_t, uint64_t, uint64_t, uint64_t, uint8_t *, size_t);
int64_t vb_zxing_qr_text(const uint8_t *, size_t, uint64_t, uint8_t *, size_t);
int64_t vb_zxing_pdf_text(const uint32_t *, size_t, uint64_t, const uint64_t *, size_t, uint8_t *, size_t);
int64_t vb_zxing_qr_mend(uint32_t *, size_t, uint64_t);
int64_t vb_zxing_draw(const uint8_t *, size_t, uint64_t, uint64_t, uint8_t *, size_t);
int64_t vb_ocr_boxes(const float *, size_t, uint64_t, uint64_t, float *, size_t);
int64_t vb_ocr_letters(const float *, size_t, uint64_t, uint64_t, const uint8_t *, size_t, uint8_t *, size_t, float *, size_t);
int64_t vb_ocr_group(const float *, size_t, const uint8_t *, size_t, uint8_t *, size_t);
int32_t fz_zx_last_trap_code(void); int32_t fz_ocr_last_trap_code(void);
static const char *target; static uint8_t out[1 << 17];
static void stop(const char *why, long long n) { fprintf(stderr, "FINDING %s: %s %lld\n", target, why, n); abort(); }
static void traps(void) { if (fz_zx_last_trap_code()) stop("trap", fz_zx_last_trap_code()); if (fz_ocr_last_trap_code()) stop("trap", fz_ocr_last_trap_code()); }
static void rgba(uint8_t *p, size_t n, int light) { p[4 * n] = p[4 * n + 1] = p[4 * n + 2] = light; p[4 * n + 3] = 255; }

/* FZ_PICTURES=<folder>: each picture as checks/packages/zxing keeps them, width and height and four bytes a pixel, for the original to read. */
static void keep(const uint8_t *p, uint32_t w, uint32_t h, int each) {
    static int all; const char *to = getenv("FZ_PICTURES"); if (!to) return;
    char f[600]; snprintf(f, sizeof f, "%s/%s-%05d", to, target, all++); FILE *o = fopen(f, "wb"); if (!o) exit(1);
    fwrite(&w, 4, 1, o); fwrite(&h, 4, 1, o);
    for (size_t i = 0; i < (size_t)w * h; i++) { uint8_t px[4]; if (each == 1) rgba(px, 0, p[i]); else memcpy(px, p + 4 * i, 4); fwrite(px, 4, 1, o); }
    fclose(o);
}
static int unread(void) { return getenv("FZ_PICTURES") != NULL; }

static void pixels(const uint8_t *d, size_t n) {
    if (n < 5) return;
    uint64_t kind = d[0] % 6, w = d[1], h = d[2], s = d[3];
    if (d[0] & 64) { w = (n - 5) / (kind ? 4 : 1); h = 1 + d[2] % 200; w = w / h; s = w; }
    if (d[0] & 128) { uint64_t odd[] = {0, 1ull << 31, 1ull << 32, 1ull << 62, 1ull << 63, ~0ull}; if (d[4] & 1) w = odd[d[1] % 6]; if (d[4] & 2) h = odd[d[2] % 6]; if (d[4] & 4) s = odd[d[3] % 6]; }
    uint8_t *own = malloc(n - 5 + 1); memcpy(own, d + 5, n - 5);
    vb_zxing_read(kind, own, n - 5, s, w, h, out, sizeof out); traps(); free(own);
}
static void modules(const uint8_t *d, size_t n) {
    if (n < 4) return;
    size_t w = 1 + d[1] % 180, h = (n - 3) * 8 / w, big = 1 + d[2] % 4; if (!h) return;
    if (h > 180) h = 180;
    size_t W = (w + 8) * big, H = (h + 8) * big; int kind = d[0] % 6, each = kind ? 4 : 1;
    uint8_t *p = malloc(W * H * each); memset(p, 255, W * H * each);
    for (size_t y = 0; y < h * big; y++) for (size_t x = 0; x < w * big; x++) {
        size_t bit = y / big * w + x / big, at = (y + 4 * big) * W + x + 4 * big;
        int light = d[3 + bit / 8] >> (bit % 8) & 1 ? 0 : 255;
        if (each == 1) p[at] = light; else rgba(p, at, light);
    }
    keep(p, W, H, each);
    vb_zxing_read(kind, p, W * H * each, W, W, H, out, sizeof out); traps(); free(p);
}
static void round_trip(const uint8_t *d, size_t n) {
    if (n < 6) return;
    static uint8_t code[200 * 200];
    size_t flips = d[2] % 4, big = 2 + d[1] % 4; if (n < 3 + 2 * flips + 1) return;
    const uint8_t *text = d + 3 + 2 * flips; size_t len = n - 3 - 2 * flips;
    for (size_t i = 0; i < len; i++) if (text[i] < 32 || text[i] > 126) return;   /* ZXing guesses at other letters */
    int64_t side = vb_zxing_draw(text, len, d[0] % 4, d[0] >> 2 & 1, code, sizeof code); traps();
    if (side == -2) stop("a code larger than any", side);
    if (side < 1) { if (len < 1000) stop("no code for a short text", side); return; }
    /* `way` 0 has a rim of its own or none: four modules more never hurt. */
    size_t W = (side + 8) * big; uint8_t *p = malloc(W * W * 4); memset(p, 255, W * W * 4);
    for (size_t y = 0; y < side * big; y++) for (size_t x = 0; x < side * big; x++) if (code[y / big * side + x / big]) rgba(p, (y + 4 * big) * W + x + 4 * big, 0);
    for (size_t i = 0; i < flips; i++) { size_t at = ((size_t)d[3 + 2 * i] << 8 | d[4 + 2 * i]) * 7919 % (W * W); rgba(p, at, 255 - p[4 * at]); }
    keep(p, W, W, 4);
    for (int kind = 1; kind < 3 && !unread(); kind++) {
        int64_t got = vb_zxing_read(kind, p, W * W * 4, W, W, W, out, sizeof out); traps();
        if (got >= 0 ? (size_t)got != len || memcmp(out, text, len) : 0) stop("another text read, kind", kind);
    }
    free(p);
}
static void qrtext(const uint8_t *d, size_t n) { if (n) { vb_zxing_qr_text(d + 1, n - 1, d[0] % 42, out, sizeof out); traps(); } }
static void pdftext(const uint8_t *d, size_t n) {
    if (n < 4) return;
    size_t k = (n - 3) / 2, lost = d[2] % 8; uint32_t *w = malloc(4 * k + 4); uint64_t miss[8];
    for (size_t i = 0; i < k; i++) w[i] = (d[3 + 2 * i] << 8 | d[4 + 2 * i]) % (d[0] & 1 ? 1000 : 929);
    for (size_t i = 0; i < lost; i++) miss[i] = k ? (d[1] * 31 + i * 7) % (k + 1) : 0;
    vb_zxing_pdf_text(w, k, d[1] % 33, miss, d[0] & 2 ? lost : 0, out, sizeof out); traps(); free(w);
}
static void mend(const uint8_t *d, size_t n) {
    if (n < 2) return;
    uint32_t w[256], was[256]; size_t k = n - 1 > 255 ? 255 : n - 1, checks = d[0];
    for (size_t i = 0; i < k; i++) was[i] = w[i] = d[1 + i];
    int64_t wrong = vb_zxing_qr_mend(w, k, checks); traps();
    /* All zeros is a code whatever the checks are: with no more than half as many bytes wrong, it comes back. */
    if (checks >= 2 && k > checks) {
        uint32_t z[256] = {0}; int64_t hurt = 0; for (size_t i = 0; i + 1 < k && hurt < (int64_t)checks / 2; i += 2) { size_t at = was[i] % k; if (!z[at] && was[i + 1]) z[at] = was[i + 1], hurt++; }
        int64_t got = vb_zxing_qr_mend(z, k, checks); traps(); if (got != hurt) stop("a code hurt within its limit is not mended", got);
        for (size_t i = 0; i < k; i++) if (z[i]) stop("mended into another", i);
    }
    /* Mended words need no mending, and no more than half as many as there are checks can have been wrong. */
    if (wrong >= 0) { int64_t diff = 0; for (size_t i = 0; i < k; i++) diff += w[i] != was[i]; if (diff > (int64_t)checks / 2) stop("more mended than can be", diff); if (vb_zxing_qr_mend(w, k, checks)) stop("mended words mended again", wrong); traps(); }
}
static float number(uint8_t b) { static const float odd[] = {0, -0.0f, 1, -1, 1e38f, -1e38f, 1e-38f, 0.3f, 1.0f / 0.0f, -1.0f / 0.0f, 0.0f / 0.0f, 65536, 2147483648.0f, 1.8e19f, 0.5f, 0.6f}; return b < 16 ? odd[b] : b / 255.0f; }
static float *numbers(const uint8_t *d, size_t n) { float *f = malloc(4 * n + 4); for (size_t i = 0; i < n; i++) f[i] = number(d[i]); return f; }
static void boxes(const uint8_t *d, size_t n) { if (n < 2) return; size_t w = 1 + d[0] % 64, h = (n - 1) / w; float *f = numbers(d + 1, w * h); vb_ocr_boxes(f, w * h, w, h, (float *)out, sizeof out / 4); traps(); free(f); }
static void letters(const uint8_t *d, size_t n) { if (n < 2) return; size_t c = 1 + d[0] % 12, s = (n - 1) / c; float sure[1], *f = numbers(d + 1, s * c); vb_ocr_letters(f, s * c, s, c, (const uint8_t *)"a\nb\n\xc3\xa9\n1\n \n", 11, out, sizeof out, sure, 1); traps(); free(f); }
static void group(const uint8_t *d, size_t n) { if (!n) return; size_t k = d[0] % 40 * 3; if (n - 1 < k) return; float *f = numbers(d + 1, k); for (size_t i = 0; i < k; i++) f[i] *= 100; vb_ocr_group(f, k, d + 1 + k, n - 1 - k, out, sizeof out); traps(); free(f); }

static const struct { const char *name; void (*run)(const uint8_t *, size_t); } T[] = {{"pixels", pixels}, {"modules", modules}, {"round", round_trip}, {"qrtext", qrtext}, {"pdftext", pdftext}, {"mend", mend}, {"boxes", boxes}, {"letters", letters}, {"group", group}};
static int at = -1;
int LLVMFuzzerInitialize(int *argc, char ***argv) {
    (void)argc; (void)argv; target = getenv("FZ");
    for (unsigned i = 0; i < sizeof T / sizeof *T; i++) if (target && !strcmp(target, T[i].name)) at = i;
    if (at < 0) { fprintf(stderr, "FZ=<target>:\n"); for (unsigned i = 0; i < sizeof T / sizeof *T; i++) fprintf(stderr, "  %s\n", T[i].name); exit(2); }
    const char *seeds = getenv("FZ_SEEDS");   /* for `modules`: real codes, as bits */
    if (seeds) { static uint8_t code[200 * 200]; for (int i = 0; i < 40; i++) { char t[400]; int n = snprintf(t, 9 + i * 7, "https://vulti.org/c#VULTI1:%0300d", i); if (n > 8 + i * 7) n = 8 + i * 7;
        int64_t s = vb_zxing_draw((uint8_t *)t, n, i % 4, 0, code, sizeof code); if (s < 1 || s > 180) continue; char f[500]; snprintf(f, sizeof f, "%s/code-%02d", seeds, i); FILE *o = fopen(f, "wb"); if (!o) exit(1);
        uint8_t h[3] = {1 + i % 3, s - 1, 1 + i % 3}; fwrite(h, 1, 3, o); uint8_t b = 0; for (int64_t j = 0; j < s * s; j++) { b |= (code[j] != 0) << (j % 8); if (j % 8 == 7 || j == s * s - 1) { fputc(b, o); b = 0; } } fclose(o); } exit(0); }
    return 0;
}
int LLVMFuzzerTestOneInput(const uint8_t *d, size_t n) { T[at].run(d, n); return 0; }
