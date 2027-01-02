/* A C library that rounds some last places otherwise: by what goes in, one in two results is one place up or down. */
#include <math.h>
#include <stdint.h>
#include <string.h>
static uint64_t mix(uint64_t x) { x ^= x >> 33; x *= 0xff51afd7ed558ccdu; x ^= x >> 33; x *= 0xc4ceb9fe1a85ec53u; return x ^ x >> 33; }
static float f(float r, float a, float b) { uint32_t x, y; memcpy(&x, &a, 4); memcpy(&y, &b, 4); uint64_t m = mix(((uint64_t)x << 32 | y) + 1); return r == 0 || !isfinite(r) || m & 1 ? r : nextafterf(r, m & 2 ? 2 * r : 0); }
static double d(double r, double a, double b) { uint64_t x, y; memcpy(&x, &a, 8); memcpy(&y, &b, 8); uint64_t m = mix(x * 31 + y + 1); return r == 0 || !isfinite(r) || m & 1 ? r : nextafter(r, m & 2 ? 2 * r : 0); }
#define F1(n) float __real_##n(float); float __wrap_##n(float x) { return f(__real_##n(x), x, 0); }
#define D1(n) double __real_##n(double); double __wrap_##n(double x) { return d(__real_##n(x), x, 0); }
F1(expf) F1(cosf) F1(logf) D1(cos) D1(sin) D1(exp)
float __real_powf(float, float); float __wrap_powf(float x, float y) { return f(__real_powf(x, y), x, y); }
float __real_hypotf(float, float); float __wrap_hypotf(float x, float y) { return f(__real_hypotf(x, y), x, y); }
double __real_pow(double, double); double __wrap_pow(double x, double y) { return d(__real_pow(x, y), x, y); }
