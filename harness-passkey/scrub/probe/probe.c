/* What a call leaves in k0-k7 and in the x87/MMX registers, and whether it says
   something about the secret (EXPERIMENT, reports/crypto/passkey-scrub.md).
   Needs a processor with AVX-512BW. Prints no secret. */
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#define DECL(f) extern int64_t f(const uint8_t *, uint64_t, const uint8_t *, uint64_t);
DECL(mp_same) DECL(mp_ct) DECL(mp_text) DECL(mp_copy)
typedef int64_t (*Fn)(const uint8_t *, uint64_t, const uint8_t *, uint64_t);

static uint64_t K[8], X[16];
static const uint64_t ONES = ~0ull;

__attribute__((noinline)) static int64_t call(Fn f, const uint8_t *a, uint64_t an, const uint8_t *b, uint64_t bn) {
    int64_t r;
    register uint64_t bn_ __asm__("rcx") = bn;
    __asm__ volatile(
        "kmovq %[ones], %%k0; kmovq %[ones], %%k1; kmovq %[ones], %%k2; kmovq %[ones], %%k3;"
        "kmovq %[ones], %%k4; kmovq %[ones], %%k5; kmovq %[ones], %%k6; kmovq %[ones], %%k7;"
        "mov %%rsp, %%r12; and $-64, %%rsp; call *%[f]; mov %%r12, %%rsp;"
        "lea %[k], %%r13;"
        "kmovq %%k0, 0(%%r13); kmovq %%k1, 8(%%r13); kmovq %%k2, 16(%%r13); kmovq %%k3, 24(%%r13);"
        "kmovq %%k4, 32(%%r13); kmovq %%k5, 40(%%r13); kmovq %%k6, 48(%%r13); kmovq %%k7, 56(%%r13);"
        : "=a"(r), "+D"(a), "+S"(an), "+d"(b), "+r"(bn_), [k] "=m"(K)
        : [f] "b"(f), [ones] "m"(ONES)
        : "r8", "r9", "r10", "r11", "r12", "r13", "memory", "cc",
          "xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7", "xmm8", "xmm9", "xmm10", "xmm11", "xmm12", "xmm13", "xmm14", "xmm15",
          "xmm16", "xmm17", "xmm18", "xmm19", "xmm20", "xmm21", "xmm22", "xmm23", "xmm24", "xmm25", "xmm26", "xmm27", "xmm28", "xmm29", "xmm30", "xmm31",
          "k1", "k2", "k3", "k4", "k5", "k6", "k7");
    uint8_t area[512] __attribute__((aligned(16)));
    __asm__ volatile("fxsave64 %0" : "=m"(area));
    memcpy(X, area + 32, 128); /* st0-7, 16 bytes each */
    return r;
}

static uint64_t seed = 1;
static uint8_t next(void) { seed = seed * 6364136223846793005ull + 1442695040888963407ull; return seed >> 56; }

int main(void) {
    struct { const char *name; Fn f; } fs[] = {{"==", mp_same}, {"ct_eq", mp_ct}, {"text", mp_text}, {"copy", mp_copy}};
    int sizes[] = {16, 32, 64, 65, 100, 256};
    enum { SECRETS = 200 };
    static uint8_t s[256], g[256];
    for (int i = 0; i < 4; i++)
        for (int z = 0; z < 6; z++) {
            int n = sizes[z], varies = 0, x87 = 0, exact = 0;
            uint64_t first[8], fx[16];
            seed = 7;
            for (int t = 0; t < SECRETS; t++) {
                for (int j = 0; j < n; j++) s[j] = 0x20 + next() % 95;
                /* The guess: all one byte, the same for every secret. */
                memset(g, 0x41, n);
                s[t % n] = 0x41; s[(t * 7) % n] = 0x41;
                /* Right at both ends: a shorter way out would take the rest. */
                if (n > 16) { memset(s, 0x41, 8); memset(s + n - 8, 0x41, 8); }
                if (!t) call(fs[i].f, s, n, g, n); /* once: the first call reads the environment */
                call(fs[i].f, s, n, g, n);
                /* Of each 32 bytes, which are the guess's. */
                uint64_t eq[8] = {0};
                for (int j = 0; j < n; j++) eq[j / 32] |= (uint64_t)(s[j] == g[j]) << j % 32;
                if (!t) { memcpy(first, K, 64); memcpy(fx, X, 128); }
                for (int j = 0; j < 8; j++) varies |= (K[j] != first[j]) << j;
                x87 |= memcmp(fx, X, 128) != 0;
                int hit = 0;
                for (int j = 0; j < 8; j++)
                    for (int w = 0; w * 32 + 8 < n; w++) { /* not a last word that is all known */
                        uint32_t all = n - w * 32 >= 32 ? ~0u : (1u << (n - w * 32)) - 1;
                        hit |= eq[w] && (((uint32_t)K[j] & all) == eq[w] || ((uint32_t)~K[j] & all) == eq[w]);
                    }
                exact += hit;
            }
            printf("%-6s %3d bytes: masks that differ between %d secrets:", fs[i].name, n, SECRETS);
            if (!varies) printf(" none");
            for (int j = 0; j < 8; j++) if (varies >> j & 1) printf(" k%d", j);
            printf("; a mask says of up to 32 bytes in a row which are the guess's: %d times of %d; x87 differs: %s\n", exact, SECRETS, x87 ? "yes" : "no");
        }
}
