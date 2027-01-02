/* Does what a call does depend on the values it is given? A plugin of qemu-user 8.2, for any processor it knows. TESTS ONLY.
 * Between two marks (mark.py puts them round each call of the library) it counts for each instruction of the program how often it ran, and adds up,
 * mixed, the addresses it read or wrote on the stack and in the program's own image, tables included. Calls of one kind (same function, same lengths
 * of all that goes in and comes out) are held against the first of their kind: an instruction whose count differs lies behind a branch, and one whose
 * addresses differ made an address, of a value that is not the same in both. Which value, and whether it is a secret, is for a reader.
 * Addresses on the heap are not looked at: they change with the allocator's state.
 *   getpriority(4300, start, end of the image, the stack's place) before a call; (4301, kind) begins; (4302) ends. CT_OUT: the report. */
#include <inttypes.h>
#include <qemu-plugin.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
QEMU_PLUGIN_EXPORT int qemu_plugin_version = QEMU_PLUGIN_VERSION;
enum { KINDS = 8192, UNIT = 2 };
static uint64_t lo, hi, sp, n, passed = ~0ull; static int on; static uint64_t kind;
static uint64_t *count, *place; static uint32_t *touched; static uint64_t touches;
typedef struct { uint32_t at; uint8_t differs; uint64_t count, place; } One;                  /* an instruction that ran */
static struct { uint64_t kind, runs, other; One *all; uint64_t n; } K[KINDS]; static int kinds, full;
static uint8_t *extra; static int by(const void *a, const void *b) { uint32_t x = ((const One *)a)->at, y = ((const One *)b)->at; return (x > y) - (x < y); }
static uint64_t mix(uint64_t x) { x ^= x >> 33; x *= 0xff51afd7ed558ccdull; x ^= x >> 33; x *= 0xc4ceb9fe1a85ec53ull; return x ^ x >> 33; }
static void memory(unsigned cpu, qemu_plugin_meminfo_t info, uint64_t at, void *who) {
    (void)cpu; if (!on) return;
    if ((at >= lo && at < hi) || (at < sp + 65536 && at + (2u << 20) > sp)) place[(uintptr_t)who] += mix(at * 2 + qemu_plugin_mem_is_store(info));
}
static void ran(unsigned cpu, void *who) { (void)cpu; if (on && !count[(uintptr_t)who]++) touched[touches++] = (uint32_t)(uintptr_t)who; }
static void block(qemu_plugin_id_t id, struct qemu_plugin_tb *tb) {
    (void)id; if (!lo) return;
    for (size_t i = 0; i < qemu_plugin_tb_n_insns(tb); i++) {
        struct qemu_plugin_insn *x = qemu_plugin_tb_get_insn(tb, i); uint64_t pc = qemu_plugin_insn_vaddr(x);
        if (pc < lo || pc >= hi) continue;
        void *who = (void *)(uintptr_t)((pc - lo) / UNIT);
        qemu_plugin_register_vcpu_insn_exec_cb(x, ran, QEMU_PLUGIN_CB_NO_REGS, who);
        if (pc - lo == passed) continue;      /* CT_PASS: one instruction whose address is known to follow something public */
        qemu_plugin_register_vcpu_mem_cb(x, memory, QEMU_PLUGIN_CB_NO_REGS, QEMU_PLUGIN_MEM_RW, who);
    }
}
static void clear(void) { for (uint64_t i = 0; i < touches; i++) count[touched[i]] = place[touched[i]] = 0; touches = 0; }
/* A call that is not as the first of its kind is held against the first such one too, as a kind of its own (SECOND): a call that has two ways to go
 * and no third shows it so. */
enum { SECOND_ = 62 };
static void ended(void) {
    int k = 0; on = 0;
    while (k < kinds && K[k].kind != kind) k++;
    if (k == KINDS) { full++; clear(); return; }
    if (k == kinds) {
        kinds++; K[k].kind = kind; K[k].runs = 1; K[k].n = touches; K[k].all = calloc(touches + 1, sizeof(One));
        for (uint64_t i = 0; i < touches; i++) K[k].all[i] = (One){touched[i], 0, count[touched[i]], place[touched[i]]};
        qsort(K[k].all, touches, sizeof(One), by); clear(); return;
    }
    K[k].runs++; int any = 0;
    for (uint64_t i = 0; i < K[k].n; i++) {
        One *o = &K[k].all[i];
        if (count[o->at] != o->count) { o->differs |= 1; any = 1; }
        else if (place[o->at] != o->place) { o->differs |= 2; any = 1; }
        extra[o->at] = 1;
    }
    /* Instructions that the first of the kind never ran: taken in, as run no times by it. */
    uint64_t more = 0; for (uint64_t i = 0; i < touches; i++) more += !extra[touched[i]];
    if (more) {
        K[k].all = realloc(K[k].all, (K[k].n + more) * sizeof(One)); uint64_t m = K[k].n; any = 1;
        for (uint64_t i = 0; i < touches; i++) if (!extra[touched[i]]) K[k].all[m++] = (One){touched[i], 1, 0, 0};
    }
    for (uint64_t i = 0; i < K[k].n; i++) extra[K[k].all[i].at] = 0;
    K[k].n += more; if (more) qsort(K[k].all, K[k].n, sizeof(One), by);
    K[k].other += any;
    if (any && !(kind >> SECOND_ & 1)) { kind |= 1ull << SECOND_; ended(); return; }
    clear();
}
/* 4300 comes first of all: what runs before it is translated without the counters. */
static void asked(qemu_plugin_id_t id, unsigned cpu, int64_t num, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t a4, uint64_t a5, uint64_t a6, uint64_t a7, uint64_t a8) {
    (void)id; (void)cpu; (void)num; (void)a5; (void)a6; (void)a7; (void)a8;
    if ((uint32_t)a1 == 4300 && !lo) { hi = a3; sp = a4; n = (a3 - a2) / UNIT + 1; count = calloc(n, 8); place = calloc(n, 8); touched = malloc(n * 4); extra = calloc(n, 1); lo = a2; }
    else if ((uint32_t)a1 == 4301) { clear(); kind = a2 & 0x3ffffffffull /* a 32-bit program's comes with its sign: then it would look like a SECOND */; on = 1; }
    else if ((uint32_t)a1 == 4302 && on) ended();
}
static void done(qemu_plugin_id_t id, void *p) {
    (void)id; (void)p; FILE *f = fopen(getenv("CT_OUT"), "w"); if (!f) return;
    for (int k = 0; k < kinds; k++) {
        fprintf(f, "kind %" PRIx64 " runs %" PRIu64 " other %" PRIu64 "\n", K[k].kind, K[k].runs, K[k].other);
        for (uint64_t i = 0; i < K[k].n; i++) if (K[k].all[i].differs) fprintf(f, "%s %" PRIx64 "\n", K[k].all[i].differs & 1 ? "count" : "place", (uint64_t)K[k].all[i].at * UNIT);
    }
    if (full) fprintf(f, "not looked at: %d calls of more kinds\n", full);
    fclose(f);
}
QEMU_PLUGIN_EXPORT int qemu_plugin_install(qemu_plugin_id_t id, const qemu_info_t *info, int argc, char **argv) {
    (void)info; (void)argc; (void)argv; if (!getenv("CT_OUT")) return 1;
    if (getenv("CT_PASS")) passed = strtoull(getenv("CT_PASS"), 0, 16);
    qemu_plugin_register_vcpu_tb_trans_cb(id, block); qemu_plugin_register_vcpu_syscall_cb(id, asked); qemu_plugin_register_atexit_cb(id, done, 0);
    return 0;
}
