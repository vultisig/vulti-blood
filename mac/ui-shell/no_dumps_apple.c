// Decision 63: a failure leaves no crash file. macOS and iOS write an .ips, with every thread's registers, when a signal ends a
// process; none when the process ends itself (reports/handoff/ios/crash-1.md: 0 of 30). So the six signals end it here.
// In the Mac app (keys/no_driver.c: the program that ships, not the tests' one), its two helpers (helpers.sh) and its extensions
// (../ext/plugins.sh), and the iPhone's app (ios/ui_shell/build.sh) and extensions (ios/ext/build.sh).
// Not covered: a stack overflow off the main thread, and the system ending the process (memory, watchdog).
// Compiled and run on Linux alone (with a Blood program, before and after its runtime: 0 of 12 left anything); not yet for Apple.
// What a message says is another matter: an exception's reason and a fatalError's text are logged before any handler.
#include <fcntl.h>
#include <signal.h>
#include <stdlib.h>
#include <sys/resource.h>
#include <unistd.h>
#ifdef __APPLE__
#include <TargetConditionals.h>
#endif

static void vulti_no_dumps_ended(int n) { _exit(128 + n); }

// The main thread's, so that the handler can run when its stack is full.
static char spare[1 << 17];

__attribute__((constructor)) static void vulti_no_dumps(void) {
    // Blood's runtime in a program puts its own handlers in, which raise the signal again. Before us they are replaced below;
    // after us, this keeps them out.
    setenv("BLOOD_BACKTRACE", "0", 1);
    struct rlimit r = {0, 0};
    setrlimit(RLIMIT_CORE, &r);
    stack_t s = {.ss_sp = spare, .ss_size = sizeof spare, .ss_flags = 0};
    sigaltstack(&s, 0);
    struct sigaction a = {.sa_handler = vulti_no_dumps_ended, .sa_flags = SA_ONSTACK};
    sigemptyset(&a.sa_mask);
    const int all[] = {SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGTRAP, SIGABRT};
    for (unsigned i = 0; i < sizeof all / sizeof *all; i++) sigaction(all[i], &a, 0);
    // A Blood program writes why a trap ended it, with the values at hand, to standard error, which whoever started it may
    // keep. In a terminal a person sees it, and nobody keeps it. Not on the iPhone: Blood is a library there and writes nothing.
#if !defined(__APPLE__) || TARGET_OS_OSX
    if (!isatty(2)) {
        int none = open("/dev/null", O_WRONLY);
        if (none >= 0 && none != 2) { dup2(none, 2); close(none); }
    }
#endif
}
