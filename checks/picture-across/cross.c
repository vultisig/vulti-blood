/* Pictures with a key hidden in them, carried from one kind of machine to another. TEST KEYS ONLY: each is said in its file's name.
 *   cross write <folder> <who> <from> <count>   gallery pictures of several shapes, a key hidden in each: <who>-<n>-<key>.ppm, and the numbers of both
 *   cross read <folder>                         every .ppm and .bmp there: is it the key that the name says? */
#include "vb_mac.h"
#include <dirent.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
static const int SHAPE[6][2] = {{2048, 1536}, {1536, 2048}, {1600, 1200}, {1920, 1080}, {1080, 1920}, {1024, 1024}};
static uint64_t number(const uint8_t *p, size_t n) { uint64_t h = 0xcbf29ce484222325u; for (size_t i = 0; i < n; i++) h = (h ^ p[i]) * 0x100000001b3u; return h; }
static uint64_t handle(const uint8_t *b) { uint64_t h; memcpy(&h, b + 1, 8); return h; }
static void key_of(const char *who, int n, uint8_t k[16]) { uint64_t a = number((const uint8_t *)who, strlen(who)) + (uint64_t)n * 0x9e3779b97f4a7c15u; for (int i = 0; i < 16; i++) { a ^= a >> 30; a *= 0xbf58476d1ce4e5b9u; a ^= a >> 27; k[i] = (uint8_t)(a >> 56); } }
static int writes(const char *dir, const char *who, int from, int count) {
    size_t cap = 4u * 2048 * 2048 + 64; uint8_t *a = malloc(cap), *b = malloc(cap), *c = malloc(cap); int bad = 0;
    for (int n = from; n < from + count; n++) {
        int w = SHAPE[n % 6][0], h = SHAPE[n % 6][1]; size_t size = 4 * (size_t)w * h; uint8_t k[16], made[64];
        key_of(who, n, k);
        int g = vb_mac_emergency_gallery_picture((uint64_t)(n % 12), w, h, a, cap);
        if (g < 0 || (size_t)g < size || vb_mac_hidden_picture_from_bytes(k, 16, made, sizeof made) < 0 || made[0]) { printf("%d: no picture or key\n", n); return 1; }
        const uint8_t *p = a + ((size_t)g - size);
        int r = vb_mac_hidden_picture_hide(handle(made), p, size, w, h, b, cap);
        if (r < 13 || b[0]) { printf("%d: hide said %d, %d\n", n, r, b[0]); bad++; continue; }
        uint32_t w2, h2; memcpy(&w2, b + r - 8, 4); memcpy(&h2, b + r - 4, 4);
        char name[1024]; int at = snprintf(name, sizeof name, "%s/%s-%03d-", dir, who, n); for (int i = 0; i < 16; i++) at += sprintf(name + at, "%02x", k[i]); strcpy(name + at, ".ppm");
        FILE *f = fopen(name, "wb"); if (!f) { perror(name); return 1; }
        fprintf(f, "P6\n%u %u\n255\n", w2, h2); size_t m = (size_t)w2 * h2; for (size_t i = 0; i < m; i++) memcpy(c + 3 * i, b + 5 + 4 * i, 3);
        if (fwrite(c, 3, m, f) != m || fclose(f)) { perror(name); return 1; }
        printf("%s %d %ux%u picture %016llx hidden %016llx\n", who, n, w2, h2, (unsigned long long)number(p, size), (unsigned long long)number(b + 5, 4 * m)); fflush(stdout);
    }
    return bad != 0;
}
static uint8_t *load(const char *name, uint32_t *w, uint32_t *h) {
    FILE *f = fopen(name, "rb"); if (!f) return 0;
    fseek(f, 0, SEEK_END); long n = ftell(f); rewind(f); uint8_t *d = malloc((size_t)n + 1), *o = 0; if (fread(d, 1, (size_t)n, f) != (size_t)n) { fclose(f); free(d); return 0; } fclose(f); d[n] = 0;
    int at = 0; unsigned x, y;
    if (n > 15 && sscanf((char *)d, "P6 %u %u 255%n", &x, &y, &at) == 2 && at && x <= 16384 && y <= 16384 && (long)(at + 1 + 3ul * x * y) <= n) {
        o = malloc(4ul * x * y); const uint8_t *p = d + at + 1; for (size_t i = 0; i < (size_t)x * y; i++) { memcpy(o + 4 * i, p + 3 * i, 3); o[4 * i + 3] = 255; } *w = x; *h = y;
    } else if (n > 54 && d[0] == 'B' && d[1] == 'M') {
        uint32_t off; int32_t bw, bh; uint16_t bits; memcpy(&off, d + 10, 4); memcpy(&bw, d + 18, 4); memcpy(&bh, d + 22, 4); memcpy(&bits, d + 28, 2);
        int up = bh > 0; if (!up) bh = -bh; size_t step = bits / 8, row = (step * (size_t)bw + 3) / 4 * 4;
        if ((bits == 24 || bits == 32) && bw > 0 && bw <= 16384 && bh <= 16384 && off + row * (size_t)bh <= (size_t)n) {
            o = malloc(4ul * bw * bh); for (int j = 0; j < bh; j++) { const uint8_t *p = d + off + row * (size_t)(up ? bh - 1 - j : j); for (int i = 0; i < bw; i++) { uint8_t *q = o + 4 * ((size_t)j * bw + i); q[0] = p[step * i + 2]; q[1] = p[step * i + 1]; q[2] = p[step * i]; q[3] = 255; } } *w = bw; *h = bh;
        }
    }
    free(d); return o;
}
static int reads(const char *dir) {
    struct dirent **all; int n = scandir(dir, &all, 0, alphasort); if (n < 0) { perror(dir); return 1; }
    int good = 0, none = 0, wrong = 0, other = 0;
    for (int i = 0; i < n; i++) {
        const char *s = all[i]->d_name, *dot = strrchr(s, '.'); if (!dot || (strcasecmp(dot, ".ppm") && strcasecmp(dot, ".bmp")) || dot - s < 33) continue;
        uint8_t k[16], made[64], pic[64]; int ok = 1; for (int j = 0; j < 16; j++) { unsigned v; if (sscanf(dot - 32 + 2 * j, "%2x", &v) != 1) ok = 0; k[j] = (uint8_t)v; }
        char name[2048]; snprintf(name, sizeof name, "%s/%s", dir, s); uint32_t w, h; uint8_t *p = ok ? load(name, &w, &h) : 0;
        if (!p) { printf("NOT READ AS A FILE %s\n", s); other++; continue; }
        int f = vb_mac_emergency_key_from_picture(p, 4ul * w * h, w, h, made, sizeof made); free(p);
        if (f <= 0 || made[0]) { printf("NO KEY %s\n", s); none++; continue; }
        uint8_t yes[8] = {0}; vb_mac_hidden_picture_from_bytes(k, 16, pic, sizeof pic); int r = vb_mac_emergency_key_is_key_of(handle(made), handle(pic), yes, sizeof yes);
        if (r > 0 && yes[r - 1] == 1) good++; else { printf("ANOTHER KEY %s\n", s); wrong++; }
    }
    printf("%d of %d give the key that their name says; no key in %d, another in %d, no picture %d\n", good, good + none + wrong + other, none, wrong, other);
    return !(good && good == good + none + wrong + other);
}
int main(int c, char **v) {
    if (c == 6 && !strcmp(v[1], "write")) return writes(v[2], v[3], atoi(v[4]), atoi(v[5]));
    if (c == 3 && !strcmp(v[1], "read")) return reads(v[2]);
    fputs("cross write <folder> <who> <from> <count> | cross read <folder>\n", stderr); return 2;
}
