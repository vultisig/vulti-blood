/* A C host for the probe library, for our own testing. After a trap it prints the runtime's message. On SIGSEGV it prints
 * offsets into the module, to be resolved with the symbol file. Frame pointers are
 * walked, as the runtime's own handler does. x86-64 Linux, a test: no alternate stack. */
#define _GNU_SOURCE
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ucontext.h>
#include <unistd.h>
int32_t vb_mac_test_crash(uint64_t kind, uint8_t *out, size_t cap);
uint32_t vulti_blood_last_trap_code(void);
const char *vulti_blood_last_trap_msg(void);
extern char __executable_start[], etext[];
static void put(const char *what, uint64_t pc) {
    char line[64];
    uint64_t base = (uint64_t)__executable_start;
    if (pc < base || pc >= (uint64_t)etext) return;
    int n = snprintf(line, sizeof line, "%s +0x%llx\n", what, (unsigned long long)(pc - base));
    if (write(1, line, n) < 0) _exit(2);
}
static void on_segv(int s, siginfo_t *i, void *u) {
    (void)s; (void)i;
    greg_t *r = ((ucontext_t *)u)->uc_mcontext.gregs;
    put("pc", r[REG_RIP]);
    put("top", *(uint64_t *)r[REG_RSP] - 1); /* a leaf without a frame: its caller is on top of the stack */
    uint64_t *fp = (uint64_t *)r[REG_RBP], sp = r[REG_RSP];
    for (int k = 0; k < 32 && (uint64_t)fp >= sp && (uint64_t)fp - sp < (1 << 20) && !((uint64_t)fp & 7); k++) {
        put("ret", fp[1] - 1);
        if ((uint64_t *)fp[0] <= fp) break;
        fp = (uint64_t *)fp[0];
    }
    _exit(139);
}
int main(int argc, char **argv) {
    struct sigaction a = {0};
    a.sa_sigaction = on_segv;
    a.sa_flags = SA_SIGINFO;
    sigaction(SIGSEGV, &a, 0);
    uint8_t out[8];
    int32_t n = vb_mac_test_crash(argc > 1 ? strtoull(argv[1], 0, 10) : 1, out, sizeof out);
    printf("returned %d, trap code %u: %s\n", n, vulti_blood_last_trap_code(), vulti_blood_last_trap_msg());
    return 0;
}
