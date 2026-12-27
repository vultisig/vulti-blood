// The core's random bytes on Windows. Nothing is chosen here that the released app does not choose there.
#include <stddef.h>
#include <stdint.h>

// shares/rng.blood's only source: fills all of `buf`, at most 256 bytes, and gives 0; or -1. Windows' own generator by the very call the released
// app's Rust core makes there (getrandom 0.4.3, src/backends/windows.rs): ProcessPrng, which gives 1 when it filled everything.
__declspec(dllimport) int __stdcall ProcessPrng(unsigned char *, size_t);
int getentropy(void *buf, size_t n) { return n <= 256 && ProcessPrng(buf, n) == 1 ? 0 : -1; }
