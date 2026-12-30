// Test aid only: any fatal signal or uncaught exception ends the process with _exit, so no crash report or Mac dialog is raised.
#import <Foundation/Foundation.h>
#include <signal.h>
#include <unistd.h>
#include <stdlib.h>
static void gone(int s) { _exit(s); }
static void thrown(NSException *e) { (void)e; _exit(99); }
__attribute__((constructor)) static void guard(void) {
    stack_t st = { .ss_sp = malloc(65536), .ss_size = 65536, .ss_flags = 0 }; sigaltstack(&st, NULL);
    struct sigaction a = { 0 }; a.sa_handler = gone; a.sa_flags = SA_ONSTACK; sigemptyset(&a.sa_mask);
    int all[] = { SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGTRAP, SIGABRT, SIGSYS };
    for (unsigned i = 0; i < sizeof all / sizeof *all; i++) sigaction(all[i], &a, NULL);
    NSSetUncaughtExceptionHandler(thrown);
}
