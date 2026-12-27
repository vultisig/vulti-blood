// See f16.S. IEEE 754 binary32 to binary16 and back, ties to even, in whole numbers.
#include <stdint.h>
#include <string.h>
enum { N, N2, L, L2, S2H, H2S };
static uint16_t to16(uint32_t f) {
    uint32_t s = f >> 16 & 0x8000, m = f & 0x7fffff; int e = (int)(f >> 23 & 255);
    if (e == 255) return (uint16_t)(s | 0x7c00 | (m ? 0x200 | m >> 13 : 0));
    e -= 112;
    if (e >= 31) return (uint16_t)(s | 0x7c00);
    if (e <= 0) {
        if (e < -10) return (uint16_t)s;
        m |= 0x800000; int k = 14 - e; uint32_t r = m >> k, rest = m & ((1u << k) - 1), half = 1u << (k - 1);
        return (uint16_t)(s | (r + (rest > half || (rest == half && (r & 1)))));
    }
    uint32_t r = (uint32_t)e << 10 | m >> 13, rest = m & 0x1fff;
    return (uint16_t)(s | (r + (rest > 0x1000 || (rest == 0x1000 && (r & 1)))));
}
static uint32_t to32(uint16_t h) {
    uint32_t s = (uint32_t)(h & 0x8000) << 16, m = h & 0x3ff; int e = h >> 10 & 31;
    if (e == 31) return s | 0x7f800000 | (m ? 0x400000 | m << 13 : 0);
    if (e == 0) { if (!m) return s; e = 1; while (!(m & 0x400)) { m <<= 1; e--; } m &= 0x3ff; }
    return s | (uint32_t)(e + 112) << 23 | m << 13;
}
__attribute__((used, visibility("hidden"))) void vulti_f16_convert(uint32_t what, uint8_t (*q)[16]) {
    uint32_t kind = what & 255, d = what >> 8 & 255, n = what >> 16; uint8_t in[16], out[16] = {0}; memcpy(in, q[n], 16);
    if (kind == N2) memcpy(out, q[d], 8);
    if (kind == N || kind == N2) for (int i = 0; i < 4; i++) { uint32_t f; memcpy(&f, in + 4 * i, 4); uint16_t h = to16(f); memcpy(out + 2 * i + (kind == N2 ? 8 : 0), &h, 2); }
    if (kind == L || kind == L2) for (int i = 0; i < 4; i++) { uint16_t h; memcpy(&h, in + 2 * i + (kind == L2 ? 8 : 0), 2); uint32_t f = to32(h); memcpy(out + 4 * i, &f, 4); }
    if (kind == S2H) { uint32_t f; memcpy(&f, in, 4); uint16_t h = to16(f); memcpy(out, &h, 2); }
    if (kind == H2S) { uint16_t h; memcpy(&h, in, 2); uint32_t f = to32(h); memcpy(out, &f, 4); }
    memcpy(q[d], out, 16);
}
