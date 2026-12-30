// At the end of the process (before _exit, abort, exit_group by libc): how many places hold each tag's pattern, in every writable mapping.
#define _GNU_SOURCE
#include <dlfcn.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/uio.h>
#include <unistd.h>
static void look(const char *at) {
  static int once; if (once++) return; static unsigned char b[1<<20]; long n[4] = {0}; FILE *m = fopen("/proc/self/maps", "r"); char l[512];
  while (fgets(l, sizeof l, m)) { unsigned long a, z; char p[5]; if (sscanf(l, "%lx-%lx %4s", &a, &z, p) != 3 || p[0] != 'r' || p[1] != 'w') continue;
    for (; a < z; a += sizeof b - 16) { size_t w = z - a < sizeof b ? z - a : sizeof b; if (a >= (unsigned long)b - sizeof b && a < (unsigned long)b + sizeof b) break;
      struct iovec x = {b, w}, y = {(void*)a, w}; ssize_t g = process_vm_readv(getpid(), &x, 1, &y, 1, 0); for (ssize_t i = 0; i + 8 <= g; i++) if (b[i] >= 0x51 && b[i] <= 0x53 && b[i+1]==0xA1 && b[i+2]==0xA2 && b[i+3]==0xA3 && b[i+4]==0xA4 && b[i+5]==0xA5) { n[b[i]-0x51]++; if (getenv("WHERE") && b[i]==0x52 && n[1] < 40) dprintf(1, "  %lx in %s", a + i, l); } if (z - a <= sizeof b) break; } }
  memset(b, 0, sizeof b); dprintf(1, "%s: plain %ld, wiped %ld, secret %ld\n", at, n[0], n[1], n[2]); }
void _exit(int c) { look("_exit"); ((void(*)(int))dlsym(RTLD_NEXT, "_exit"))(c); __builtin_unreachable(); }
void abort(void) { look("abort"); ((void(*)(void))dlsym(RTLD_NEXT, "abort"))(); __builtin_unreachable(); }
int raise(int s) { look("raise"); return ((int(*)(int))dlsym(RTLD_NEXT, "raise"))(s); }
__attribute__((destructor)) static void end(void) { look("exit"); }
