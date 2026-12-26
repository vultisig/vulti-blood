/* Each sentence of 08-comment-for-950.md that can be run. Secrets are made up. */
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
uint64_t tc_keep(uint64_t *, size_t, uint64_t *, size_t, uint64_t), tc_end(uint64_t), tc_plain(uint64_t),
    tc_outer(uint64_t *, size_t, uint64_t, uint64_t), tc_vec(uint64_t *, size_t, uint64_t);
int blood_last_trap_code(void);
void tc_note(const uint8_t *p, size_t n, uint64_t *out, size_t m) { (void)n; if (m) out[0] = (uint64_t)(uintptr_t)p; }
static int all(uint64_t at, uint8_t v) { const volatile uint8_t *p = (void *)(uintptr_t)at; for (int i = 0; i < 32; i++) if (p[i] != v) return 0; return 1; }
static int bad; static uint64_t in_at, in_h, out_at;
#define SAY(ok, what) do { int o = (ok); printf("%s  %s\n", o ? "yes" : "NO ", what); bad += !o; } while (0)
static void *trap_alone(void *x) { (void)x; tc_plain(9); return (void *)(intptr_t)blood_last_trap_code(); }
static void *end_it(void *h) { return (void *)(uintptr_t)tc_end(*(uint64_t *)h); }
static void *keep_there(void *h) { uint64_t at; tc_keep(&at, 1, h, 1, 0); return (void *)(uintptr_t)at; }
uint64_t tc_back(uint64_t which) {
  pthread_t t; void *r;
  if (which == 1) { tc_keep(&in_at, 1, &in_h, 1, 0); }                 /* inner returns, its secret lives on */
  if (which == 2) { tc_keep(&in_at, 1, &in_h, 1, 9); }                 /* inner traps */
  if (which == 3) { pthread_create(&t, 0, trap_alone, 0); pthread_join(t, &r); if (!r) bad++; } /* another thread traps */
  if (which == 2) SAY(all(in_at, 0) && all(out_at, 0x77), "nested: the inner call's trap zeroes the inner secret, not the outer one");
  if (which == 3) SAY(all(out_at, 0x77), "a trap on another thread leaves this thread's secret as it is");
  return 0; }
int main(void) {
  uint64_t at = 0, h = 0; void *r; pthread_t t;
  tc_keep(&at, 1, &h, 1, 0); int kept = blood_last_trap_code() == 0 && h;
  tc_plain(9); int trapped = blood_last_trap_code() != 0;
  SAY(kept && trapped && all(at, 0x5a), "kept in a handle by an earlier call: a later call's trap leaves it");
  tc_keep(&in_at, 1, &in_h, 1, 9); SAY(all(in_at, 0) && all(at, 0x5a), "and so does a later call that makes and loses one of its own");
  SAY(tc_end(h) == 1 + 32 * 0x5a, "it still opens with its value and can be wiped");
  h = 0; tc_keep(&at, 1, &h, 1, 9); SAY(blood_last_trap_code() && h && all(at, 0), "made in the trapped call and already in a handle: zeroed");
  SAY(tc_end(h) == 1, "that handle still opens, on zeros, and can be ended");
  tc_outer(&out_at, 1, 1, 9); SAY(blood_last_trap_code() && all(in_at, 0) && all(out_at, 0), "nested: what the inner call kept passes to the outer, whose trap zeroes it");
  tc_end(in_h);
  tc_outer(&out_at, 1, 2, 0); tc_end(in_h);
  tc_outer(&out_at, 1, 3, 0);
  h = 0; tc_keep(&at, 1, &h, 1, 0); pthread_create(&t, 0, end_it, &h); pthread_join(t, &r); int moved = (uintptr_t)r == 1 + 32 * 0x5a;
  tc_plain(9); tc_keep(&at, 1, &h, 1, 0); SAY(moved && all(at, 0x5a) && tc_end(h) == 1 + 32 * 0x5a, "made on one thread, wiped on another: both go on working");
  pthread_create(&t, 0, keep_there, &h); pthread_join(t, &r); SAY(all((uintptr_t)r, 0x5a) && tc_end(h) == 1 + 32 * 0x5a, "made on a thread that has ended, wiped here");
  tc_vec(&at, 1, 9); SAY(blood_last_trap_code() && all(at, 0x44), "not covered: the bytes of a Secret<Vec<u8>> are still there after the trap");
  puts(bad ? "SOME DO NOT HOLD" : "all hold"); return bad != 0; }
