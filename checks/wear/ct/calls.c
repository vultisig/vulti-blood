/* From where the compiler's helpers are called, and where that is not equally often in calls of one kind. A plugin of qemu-user 8.2, beside plugin.c: on 32 bits much goes through
 * them (a 64-bit division, copying), and a helper's name alone does not say for whom. SITES: the places of the calls, in hex, one a line (ct.py sites). TESTS ONLY.
 * Says: "site PLACE op FUNCTION n TIMES" and "varies PLACE op FUNCTION". The marks are those of ct.py's driver. */
#include <inttypes.h>
#include <qemu-plugin.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
QEMU_PLUGIN_EXPORT int qemu_plugin_version = QEMU_PLUGIN_VERSION;
enum { OPS = 512, N = 1 << 23 };
static uint64_t lo; static int on; static unsigned op; static uint8_t *isbl; typedef struct { uint32_t at; uint16_t op; uint32_t n; } E; static E *e; static size_t ne; static uint64_t kind; static uint32_t *now, *tch; static size_t nt; typedef struct { uint64_t kind; uint32_t *first; uint8_t *varies; uint32_t runs; } K; static K k_[4096]; static int nk; static uint32_t *ix; static uint32_t nsite;
static void ran(unsigned cpu, void *who) { (void)cpu; if (!on) return; now[ix[(uint32_t)(uintptr_t)who]]++; uint32_t at = (uint32_t)(uintptr_t)who; for (size_t i = 0; i < ne; i++) if (e[i].at == at && e[i].op == op) { e[i].n++; return; } e[ne++] = (E){at, (uint16_t)op, 1}; }
static void block(qemu_plugin_id_t id, struct qemu_plugin_tb *tb) { (void)id; if (!lo) return;
    for (size_t i = 0; i < qemu_plugin_tb_n_insns(tb); i++) { struct qemu_plugin_insn *x = qemu_plugin_tb_get_insn(tb, i);
        uint64_t pc = qemu_plugin_insn_vaddr(x); if (pc < lo) continue; uint32_t off = (uint32_t)(pc - lo); if (off < N && isbl[off]) qemu_plugin_register_vcpu_insn_exec_cb(x, ran, QEMU_PLUGIN_CB_NO_REGS, (void *)(uintptr_t)off); } }
static void asked(qemu_plugin_id_t id, unsigned v, int64_t num, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t a4, uint64_t a5, uint64_t a6, uint64_t a7, uint64_t a8) { (void)id; (void)v; (void)num; (void)a3; (void)a4; (void)a5; (void)a6; (void)a7; (void)a8;
    if ((uint32_t)a1 == 4300 && !lo) lo = a2; if ((uint32_t)a1 == 4301) { on = 1; op = a2 & 511; kind = a2 & 0x3ffffffffull; memset(now, 0, nsite * 4); } if ((uint32_t)a1 == 4302) { on = 0; int i = 0; while (i < nk && k_[i].kind != kind) i++; if (i == nk) { nk++; k_[i].kind = kind; k_[i].first = malloc(nsite * 4); memcpy(k_[i].first, now, nsite * 4); k_[i].varies = calloc(nsite, 1); } k_[i].runs++; for (uint32_t j = 0; j < nsite; j++) if (now[j] != k_[i].first[j]) k_[i].varies[j] = 1; } }
static void done(qemu_plugin_id_t id, void *p) { (void)id; (void)p; for (int i = 0; i < nk; i++) for (uint32_t a = 0; a < N; a++) if (isbl[a] && k_[i].varies[ix[a]]) fprintf(stderr, "varies %x op %u\n", a, (unsigned)(k_[i].kind & 511)); for (size_t i = 0; i < ne; i++) fprintf(stderr, "site %x op %u n %u\n", e[i].at, e[i].op, e[i].n); }
QEMU_PLUGIN_EXPORT int qemu_plugin_install(qemu_plugin_id_t id, const qemu_info_t *info, int argc, char **argv) { (void)info; (void)argc; (void)argv;
    isbl = calloc(N, 1); ix = calloc(N, 4); e = calloc(1 << 16, sizeof *e); FILE *f = fopen(getenv("SITES"), "r"); unsigned a; while (fscanf(f, "%x", &a) == 1) if (a < N && !isbl[a]) { isbl[a] = 1; ix[a] = nsite++; } fclose(f); now = calloc(nsite, 4);
    qemu_plugin_register_vcpu_tb_trans_cb(id, block); qemu_plugin_register_vcpu_syscall_cb(id, asked); qemu_plugin_register_atexit_cb(id, done, 0); return 0; }
