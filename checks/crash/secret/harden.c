/* What an app does first to leave nothing at a crash, put before the probe's main: no core, no stderr,
 * and its own handler, which only exits. Preloaded here; an app calls the same from its own start. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <fcntl.h>
#include <signal.h>
#include <sys/prctl.h>
#include <unistd.h>
static int (*real_main)(int, char **, char **);
static void die(int s) { _exit(128 + s); }
static void harden(void) {
    prctl(PR_SET_DUMPABLE, 0);
    int n = open("/dev/null", O_WRONLY);
    dup2(n, 2);
    struct sigaction a = {0};
    a.sa_handler = die;
    a.sa_flags = SA_ONSTACK;
    int sigs[6] = {SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGTRAP, SIGABRT};
    for (int i = 0; i < 6; i++) sigaction(sigs[i], &a, 0);
}
static int wrapped(int c, char **v, char **e) { harden(); return real_main(c, v, e); }
int __libc_start_main(int (*m)(int, char **, char **), int argc, char **argv, void (*init)(void),
                      void (*fini)(void), void (*rtld_fini)(void), void *end) {
    int (*next)() = (int (*)())dlsym(RTLD_NEXT, "__libc_start_main");
    real_main = m;
    return next(wrapped, argc, argv, init, fini, rtld_fini, end);
}
