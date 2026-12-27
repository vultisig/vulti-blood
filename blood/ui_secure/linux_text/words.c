// What the Linux host's text code keeps of the words it drew and measured, with the real HarfBuzz, FreeType and
// Fontconfig, without a window or a GPU. It searches all its own writable memory for pieces of six characters: as
// bytes, as code points and as the glyphs they became, in every spacing that the caches use. `words forget` must find
// none after the two calls that `Scene.forget_drawn` leads to; `words keep` leaves them out and must find some.
// Link it with -z now: else the dynamic linker saves the vector registers, with the last text in them, on the stack.
#define _GNU_SOURCE
#include "text_linux.c"
#include <fcntl.h>
#include <malloc.h>
#include <time.h>
#include <unistd.h>

enum { LEN = 40, PIECE = 6, BLOCK = 1 << 16 };
static const uint8_t HIDDEN[LEN + 1] = "\x0b\x2d\x3f\x28\x6e\x2e\x23\x6d\x2f\x33\x6c\x35\x6b\x2a\x6a\x3b\x69\x29\x68\x3e\x62\x3c\x63\x3d\x32\x6d\x30\x6e\x31\x6f\x36\x68\x20\x6b\x22\x69\x39\x62\x2c\x63";
static uint32_t want[2][LEN]; // Code points and glyphs, each xor KEY.
#define KEY 0x5A5A5A5Au
static uint8_t own[BLOCK + 256];

// Growing always moves, for the libraries too: what stays behind must not hang on whether there was room after the block.
void *realloc(void *old, size_t n) {
    void *p = n ? malloc(n) : NULL;
    if (p && old) { size_t had = malloc_usable_size(old); memcpy(p, old, had < n ? had : n); }
    if (p || !n) free(old);
    return p;
}

static uint32_t at(const uint8_t *p, int wide) { uint32_t v = 0; memcpy(&v, p, (size_t)wide); return v; }
static long pieces(const uint8_t *b, size_t n) {
    static const struct { int wide, step; } FORMS[] = { {1, 1}, {2, 2}, {4, 4}, {4, 20}, {4, 24} };
    long found = 0;
    // Which low bytes begin a piece: most of the memory is passed over with one look for each byte.
    static bool begins[2][256]; static bool ready;
    if (!ready && want[1][0]) {
        for (int k = 0; k + PIECE <= LEN; k++) for (int what = 0; what < 2; what++) begins[what][(want[what][k] ^ KEY) & 0xFFu] = true;
        ready = true;
    }
    for (int form = 0; form < 5; form++) for (int what = 0; what < (form == 0 ? 1 : 2); what++) {
        int w = FORMS[form].wide, step = FORMS[form].step;
        size_t span = (size_t)(step * (PIECE - 1) + w);
        for (size_t i = 0; i + span <= n; i++) {
            if (!begins[what][b[i]]) continue;
            uint32_t first = at(b + i, w);
            for (int k = 0; k + PIECE <= LEN; k++) {
                if ((want[what][k] ^ KEY) != first) continue;
                int j = 1;
                while (j < PIECE && at(b + i + (size_t)(step * j), w) == (want[what][k + j] ^ KEY)) j++;
                if (j == PIECE) found++;
            }
        }
    }
    return found;
}

static long search(void) {
    int mem = open("/proc/self/mem", O_RDONLY); FILE *maps = fopen("/proc/self/maps", "r");
    char line[512]; long found = 0; unsigned long mine = (unsigned long)own;
    while (mem >= 0 && maps && fgets(line, sizeof line, maps)) {
        unsigned long a, b; char mode[8];
        if (sscanf(line, "%lx-%lx %7s", &a, &b, mode) != 3 || mode[0] != 'r' || mode[1] != 'w' || strstr(line, "[v")) continue;
        while (a < b) {
            if (a >= mine && a < mine + sizeof own) { a = mine + sizeof own; continue; }
            size_t n = b - a < BLOCK ? b - a : BLOCK;
            if (a < mine && a + n > mine) n = mine - a;
            ssize_t got = pread(mem, own, n, (off_t)a);
            if (got <= 0) break;
            found += pieces(own, (size_t)got);
            a += (size_t)got < b - a && got > 200 ? (size_t)got - 125 : (size_t)got; // A piece is 124 bytes at the most.
        }
    }
    if (maps) fclose(maps);
    if (mem >= 0) close(mem);
    return found;
}

static __attribute__((noinline)) int draw(UiText *t, uint32_t copies, float high, uint16_t size, uint8_t face) {
    uint32_t len = copies * (LEN + 1u);
    // Not from the heap: they would lie down on what others left there.
    static uint8_t text[200 * (LEN + 1)]; static GlyphInst out[20000]; static ClipRect clips[64];
    if (len > sizeof text) return 0;
    for (uint32_t i = 0; i < len; i++) text[i] = i % (LEN + 1u) == LEN ? ' ' : HIDDEN[i % (LEN + 1u)] ^ 0x5A;
    TextRun run = { .rect = { 0, 0, high > 40.0f ? 300.0f : 5000.0f, high }, .byte_len = len, .size_milli = size, .face = face, .rgba = { 9, 9, 9, 255 } };
    uint32_t n_clips = 0, n = ui_text_shape(t, &run, 1, text, len, false, out, 0, 20000, clips, &n_clips, 64, 0);
    float w = ui_text_measure(t, 2.0f, text, len, 13.0f, face, NULL, 0);
    if (!want[1][0]) for (int i = 0; i < LEN && (uint32_t)i < t->shaped_cap; i++) want[1][i] = t->shaped[i].gid ^ KEY;
    ui_linux_wipe(text, len); ui_linux_wipe(out, sizeof out);
    return n > 0 && (len > 4096 || w > 0.0f);
}

// The slanted faces and the bold monospaced ones are faces of their own, and their capitals and small letters stand in the text's.
static int faces(void) {
    UiText *t = ui_text_create(2.0f);
    if (!t) { puts("FAIL no fonts"); return 2; }
    static const uint8_t of[] = { 0, 2, 3, 4, UI_FACE_ITALIC, UI_FACE_SEMIBOLD_ITALIC, UI_FACE_BOLD_ITALIC, UI_FACE_MONO_BOLD, UI_FACE_MONO_ITALIC, UI_FACE_MONO_BOLD_ITALIC };
    int same = 0, uneven = 0, n = (int)(sizeof of);
    for (int i = 0; i < n; i++) {
        for (int j = 0; j < i; j++) if (!strcmp(t->faces[of[i]].path, t->faces[of[j]].path) && t->faces[of[i]].index == t->faces[of[j]].index) same++;
        const char *cut = strrchr(t->faces[of[i]].path, '/');
        float wide = ui_text_measure(t, 2.0f, (const uint8_t *)"mmmm", 4, 14.0f, of[i], NULL, 0), thin = ui_text_measure(t, 2.0f, (const uint8_t *)"iiii", 4, 14.0f, of[i], NULL, 0);
        bool mono = of[i] == 4 || of[i] >= UI_FACE_MONO_BOLD;
        if ((fabsf(wide - thin) < 0.01f) != mono) uneven++;
        printf("  %2d %s\n", of[i], cut ? cut + 1 : "-");
    }
    ui_text_destroy(t);
    bool good = same == 0 && uneven == 0;
    printf("%s faces: %d of %d are another's file, %d measure as another kind\n", good ? "PASS" : "FAIL", same, n, uneven);
    return !good;
}

int main(int argc, char **argv) {
    if (argc == 2 && !strcmp(argv[1], "faces")) return faces();
    // What is freed stays where it can be searched, instead of going back to the system.
    mallopt(M_MMAP_THRESHOLD, 1 << 25); mallopt(M_TRIM_THRESHOLD, 1 << 30);
    bool forget = argc == 2 && !strcmp(argv[1], "forget");
    for (int i = 0; i < LEN; i++) want[0][i] = (uint32_t)(HIDDEN[i] ^ 0x5A) ^ KEY;
    UiText *t = ui_text_create(2.0f);
    if (!t) { puts("FAIL no fonts"); return 2; }
    // Short, then longer than each buffer began with, a paragraph, another size and face, short again.
    bool ok = draw(t, 1, 20, 13 * 16, 0) && draw(t, 9, 20, 13 * 16, 0) && draw(t, 30, 600, 13 * 16, 0)
        && draw(t, 200, 5000, 13 * 16, 0) && draw(t, 2, 20, 17 * 16, 1) && draw(t, 1, 20, 13 * 16, 0);
    if (!want[1][0]) return puts("FAIL nothing was shaped"), 2;
    long before = search();
    struct timespec a, b; clock_gettime(CLOCK_MONOTONIC, &a);
    if (forget) { ui_text_forget_words(t); ui_text_forget_measured(); }
    clock_gettime(CLOCK_MONOTONIC, &b);
    long after = search();
    // It still draws, and a window that closes leaves as little.
    bool again = draw(t, 3, 20, 13 * 16, 0);
    ui_text_destroy(t);
    if (forget) ui_text_forget_measured();
    long closed = search();
    bool good = ok && again && before > 100 && (forget ? after == 0 && closed == 0 : after > 0 && closed > 0);
    printf("%s %s: drawn %d, pieces %ld, after %ld, closed %ld, %ld us\n", good ? "PASS" : "FAIL", forget ? "forget" : "keep", ok && again, before, after, closed,
        (b.tv_sec - a.tv_sec) * 1000000 + (b.tv_nsec - a.tv_nsec) / 1000);
    return !good;
}
