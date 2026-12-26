// What the machine code does with secrets, for blood/net/nacl and derp.
//   valgrind .. leak taint     secrets marked undefined: memcheck then names every
//                              branch on one and every address made from one
//   leak residue FILE          each call on a stack of its own, then all memory the
//                              process can write is searched for the secrets of FILE
//                              (`vd-derp needles FILE`). Prints names and counts, no bytes.
#define _GNU_SOURCE
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <valgrind/memcheck.h>

int64_t vn_box_shared(const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);
int64_t vn_box_seal(const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);
int64_t vn_box_open(const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);
int64_t vd_run(const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);
int32_t blood_last_trap_code(void);

static uint8_t key[32], peer[32], nonce[24], out[9000], plain[2000], back[2000], script[1024];
static size_t script_len;
static int what;
static const size_t sizes[] = {0, 1, 40, 96, 97, 500, 2000};

static void wipe(void *p, size_t n) { memset(p, 0, n); __asm__ volatile("" : : "r"(p) : "memory"); }

static int taint(void) {
    for (int i = 0; i < 32; i++) key[i] = 7 * i + 1, peer[i] = 11 * i + 3;
    fprintf(stderr, "== shared\n");
    VALGRIND_MAKE_MEM_UNDEFINED(key, 32);
    vn_box_shared(key, 32, peer, 32, back, 32);
    for (size_t s = 0; s < sizeof sizes / sizeof *sizes; s++) {
        size_t n = sizes[s];
        fprintf(stderr, "== seal %zu\n", n);
        VALGRIND_MAKE_MEM_UNDEFINED(plain, n);
        vn_box_seal(key, 32, nonce, 24, plain, n, out, n + 16);
        VALGRIND_MAKE_MEM_DEFINED(out, n + 16); // it is public now
        fprintf(stderr, "== open %zu\n", n);
        vn_box_open(key, 32, nonce, 24, out, n + 16, back, n);
    }
    // The client up to its client info: what is sent is public.
    fprintf(stderr, "== client\n");
    static const char head[] = "HTTP/1.1 101 x\r\n\r\n\x01\0\0\0\x28" "DERP\xf0\x9f\x94\x91";
    size_t n = sizeof head - 1 + 32;
    script[0] = 'r'; script[3] = n >> 8; script[4] = n;
    memcpy(script + 5, head, sizeof head - 1);
    memcpy(script + 5 + sizeof head - 1, peer, 32);
    int64_t r = vd_run((const uint8_t *)"h", 1, key, 32, (const uint8_t *)"", 0, nonce, 24, script, n + 5, out, sizeof out);
    fprintf(stderr, "== end %d, trap %d\n", r > 200, blood_last_trap_code());
    return 0;
}

static uint8_t shared_key[32];

static uint8_t f[4096]; // the file: bits turned over, and stay so
static const struct { const char *name; size_t at, n; } needle[] = {
    {"private key", 0, 32}, {"private key, clamped", 96, 32}, {"X25519 secret", 128, 32}, {"box key", 160, 32},
    {"subkey", 192, 32}, {"Poly1305 key", 224, 32}, {"key stream", 256, 544}};

// Is there at p a piece of needle k: 8 bytes, from every 4th on?
static int is(const uint8_t *p, int k) {
    int found = 0;
    for (size_t j = 0; j + 8 <= needle[k].n; j += 4) {
        const uint8_t *q = f + needle[k].at + j;
        if ((uint8_t)~p[0] != q[0] || (uint8_t)~p[1] != q[1]) continue;
        int same = 1;
        for (int m = 2; m < 8; m++) same &= (uint8_t)~p[m] == q[m];
        found += same;
    }
    return found;
}

static pthread_barrier_t gate; // done; searched

static void *call(void *_) {
    int64_t r = 0;
    switch (what) {
    case 0: r = vn_box_shared(key, 32, peer, 32, out, 32); wipe(out, 32); break;
    case 1: case 2: case 3: {
        size_t n = what == 1 ? 40 : what == 2 ? 500 : 2000;
        r = vn_box_seal(shared_key, 32, nonce, 24, plain, n, out, n + 16);
        // Zeros sealed are the key stream itself: not a residue.
        wipe(out, n + 16);
        break;
    }
    case 4: r = vd_run((const uint8_t *)"h", 1, key, 32, (const uint8_t *)"", 0, nonce, 24, script, script_len, out, 0); break;
    case 5: r = 1; memcpy(plain, shared_key, 32); break; // the search itself: must be found
    }
    // The search comes while this thread lives: ended, it gives its memory back.
    pthread_barrier_wait(&gate);
    pthread_barrier_wait(&gate);
    return (void *)(intptr_t)(r > 0);
}

int main(int argc, char **argv) {
    if (argc == 2 && !strcmp(argv[1], "taint")) return taint();
    if (argc != 3) return 2;
    FILE *in = fopen(argv[2], "rb");
    size_t len = in ? fread(f, 1, sizeof f, in) : 0;
    if (len < 7 * 32 + 578) return 2;
    fclose(in);
    static const char *calls[] = {"shared", "seal 40", "seal 500", "seal 2000", "client", "(planted)"};
    const size_t size = 1 << 20;
    int bad = 0;
    pthread_barrier_init(&gate, 0, 2);
    for (what = 0; what < 6; what++) {
        uint8_t *stack = mmap(0, size, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
        memset(plain, 0, sizeof plain);
        for (int i = 0; i < 32; i++) key[i] = ~f[i], peer[i] = ~f[32 + i], shared_key[i] = ~f[160 + i];
        for (int i = 0; i < 24; i++) nonce[i] = ~f[64 + i];
        size_t said = (uint8_t)~f[800] << 8 | (uint8_t)~f[801];
        script_len = said + 5;
        script[0] = 'r'; script[1] = script[2] = 0; script[3] = said >> 8; script[4] = said;
        for (size_t i = 0; i < said; i++) script[5 + i] = ~f[802 + i];
        pthread_attr_t a;
        pthread_t t;
        void *ok = 0;
        pthread_attr_init(&a);
        pthread_attr_setstack(&a, stack, size);
        if (pthread_create(&t, &a, call, 0)) return 2;
        pthread_barrier_wait(&gate);
        wipe(key, 32);
        wipe(shared_key, 32);
        FILE *maps = fopen("/proc/self/maps", "r");
        char line[512], buf[4096];
        setvbuf(maps, buf, _IOFBF, sizeof buf);
        size_t total = 0, hits[7] = {0}, depth[7] = {0}, elsewhere[7] = {0};
        while (fgets(line, sizeof line, maps)) {
            unsigned long lo, hi;
            char perm[5];
            if (sscanf(line, "%lx-%lx %4s", &lo, &hi, perm) != 3 || perm[0] != 'r' || perm[1] != 'w' || strstr(line, "[v")) continue;
            total += hi - lo;
            for (const uint8_t *p = (void *)lo; p + 8 <= (const uint8_t *)hi; p++)
                for (int k = 0; k < 7; k++) {
                    int n = is(p, k);
                    if (!n) continue;
                    hits[k] += n;
                    if (p >= stack && p < stack + size) depth[k] = depth[k] ? depth[k] : (size_t)(stack + size - p); else elsewhere[k] += n;
                }
        }
        fclose(maps);
        printf("%-10s %zu KiB searched:", calls[what], total >> 10);
        int found = 0;
        for (int k = 0; k < 7; k++)
            if (hits[k]) found = 1, printf(" %s %zu x 8 bytes (deepest %zu below the stack's top, %zu not on the stack);", needle[k].name, hits[k], depth[k], elsewhere[k]);
        pthread_barrier_wait(&gate);
        pthread_join(t, &ok);
        puts(found ? "" : " nothing");
        if (!ok) puts("  THE CALL FAILED");
        bad |= !ok || found != (what == 5);
        munmap(stack, size);
    }
    puts(bad ? "FAILED" : "ok");
    return bad;
}
