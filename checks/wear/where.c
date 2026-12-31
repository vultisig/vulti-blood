/* Says where a program under test was when a signal ended it. Link it beside the program (cc prog.c where.c lib.a ...): no change to either.
 * arm64 and x86-64 Linux, Android too, also under qemu-user. One line on stderr: signal, code, the address touched, pc and lr (less the
 * program's base: for llvm-symbolizer or objdump), sp, the thread; then /proc/self/maps, to see what the address was. No bytes of memory.
 * A program or library that sets its own handler for the signal later takes this one's place. TESTS ONLY. */
#define _GNU_SOURCE
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <sys/syscall.h>
#include <ucontext.h>
#include <unistd.h>
extern const char __ehdr_start[] __attribute__((visibility("hidden")));     /* the linker's: where the program begins */
static uintptr_t base; static _Alignas(16) char alt[65536];
static void fell(int s, siginfo_t *i, void *u) {
    ucontext_t *c = u; char b[512]; long n; unsigned long pc, lr = 0, sp;
#ifdef __aarch64__
    pc = c->uc_mcontext.pc; lr = c->uc_mcontext.regs[30] - base; sp = c->uc_mcontext.sp;
#else
    pc = c->uc_mcontext.gregs[REG_RIP]; sp = c->uc_mcontext.gregs[REG_RSP];
#endif
    n = snprintf(b, sizeof b, "\nwhere: signal %d code %d address %p pc base+%#lx lr base+%#lx sp %#lx thread %ld of %d base %#lx\n", s, i->si_code, i->si_addr, pc - base, lr, sp, (long)syscall(SYS_gettid), (int)getpid(), (unsigned long)base);
    n = write(2, b, (size_t)n); int f = open("/proc/self/maps", O_RDONLY);
    while ((n = read(f, b, sizeof b)) > 0) n = write(2, b, (size_t)n);
    signal(s, SIG_DFL); raise(s); _exit(128 + s);
}
__attribute__((constructor)) static void set(void) {
    static const int all[] = {SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGTRAP, SIGABRT};
    base = (uintptr_t)__ehdr_start; stack_t a = {.ss_sp = alt, .ss_size = sizeof alt}; sigaltstack(&a, 0);
    struct sigaction x = {.sa_sigaction = fell, .sa_flags = SA_SIGINFO | SA_ONSTACK};
    for (unsigned k = 0; k < sizeof all / sizeof *all; k++) sigaction(all[k], &x, 0);
}
