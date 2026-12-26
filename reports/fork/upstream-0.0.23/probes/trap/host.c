// After a trapped call: how many whole copies of the derived key are in writable memory?
#define _GNU_SOURCE
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <sys/uio.h>
#include <unistd.h>
uint64_t tr_go(const uint8_t *k, size_t n, uint64_t at); int blood_last_trap_code(void);
static uint8_t key[32];
static int count(void) { // looks for key^0x5a without holding it anywhere
  FILE *f = fopen("/proc/self/maps", "r"); char l[512]; int c = 0;
  static unsigned long lo[4096], hi[4096]; int n = 0;
  while (fgets(l, sizeof l, f)) { char p[5]; if (sscanf(l, "%lx-%lx %4s", lo + n, hi + n, p) == 3 && p[0] == 'r' && p[1] == 'w' && !strstr(l, "[v") && n < 4095) n++; }
  fclose(f); static uint8_t buf[1 << 16];
  for (int i = 0; i < n; i++) for (unsigned long a = lo[i]; a < hi[i]; a += sizeof buf - 32) {
    if (a >= (unsigned long)buf - sizeof buf && a < (unsigned long)buf + sizeof buf) continue;
    struct iovec x = {buf, sizeof buf}, y = {(void *)a, hi[i] - a < sizeof buf ? hi[i] - a : sizeof buf};
    ssize_t g = process_vm_readv(getpid(), &x, 1, &y, 1, 0);
    for (ssize_t j = 0; j + 32 <= g; j++) { int k = 0; while (k < 32 && buf[j + k] == (uint8_t)(key[k] ^ 0x5a)) k++; c += k == 32; }
  }
  return c; }
int main(void) {
  for (int i = 0; i < 32; i++) key[i] = (uint8_t)(i * 37 + 11);
  tr_go(key, 32, 3); int ok = blood_last_trap_code(), a = count();
  tr_go(key, 32, 40); int tr = blood_last_trap_code(), b = count();
  volatile uint8_t *ctl = malloc(32); for (int i = 0; i < 32; i++) ctl[i] = key[i] ^ 0x5a; int d = count();
  printf("no trap (code %d): %d copies; trapped (code %d): %d copies; control: %d\n", ok, a, tr, b, d - b); return 0; }
