// crashhook.m: CRASH TEST ONLY, linked into the test build `org.vulti.blood.crashtest` and nothing else.
// Environment (simctl: SIMCTL_CHILD_...):  VB_CT_KIND  segv | trap | abrt | exc | fatal | bloodtrap | bloodsegv | none
//   VB_CT_MODE  plain | handlers     VB_CT_AFTER  seconds after the app became active (default 6)
// At launch (a constructor, before main): the handlers of mode `handlers`. At the crash: the marked (fake) secret is read from the
// bundle's marker.txt to the C heap, Blood's heap (kinds blood*), the stack, and x19..x22; then the crash.
#import <UIKit/UIKit.h>
#include <signal.h>
#include <string.h>
#include <unistd.h>
#include "BloodApp.h"
void vb_ct_fatal(void);                 // fatal.swift: Swift's fatalError, with a fixed message

static const int Sig[] = { SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGTRAP, SIGABRT };
static const char *const SigName[] = { "SEGV", "BUS", "ILL", "FPE", "TRAP", "ABRT" };
static void only_exit(int n) { _exit(n); }
static void exc_exit(NSException *e) { (void)e; _exit(70); }

// What is installed for each signal, now: default, ours, or another's (Blood's runtime, UIKit, anything).
static void say_handlers(const char *when) {
    char line[256] = ""; 
    for (int i = 0; i < 6; i++) {
        struct sigaction a; sigaction(Sig[i], NULL, &a);
        const char *who = a.sa_handler == SIG_DFL ? "default" : a.sa_handler == SIG_IGN ? "ignored" : a.sa_handler == only_exit ? "ours" : "ANOTHER";
        strlcat(line, SigName[i], sizeof line); strlcat(line, "=", sizeof line); strlcat(line, who, sizeof line); strlcat(line, " ", sizeof line);
    }
    stack_t s; sigaltstack(NULL, &s);
    fprintf(stderr, "crashtest: handlers %s: %s altstack=%s\n", when, line, (s.ss_flags & SS_DISABLE) ? "none" : "set");
}

#define LOAD "mov x19, %[a]\n mov x20, %[b]\n mov x21, %[c]\n mov x22, %[d]\n mov x23, %[h]\n mov x24, %[s]\n"
#define ARGS : : [a] "r"(w[0]), [b] "r"(w[1]), [c] "r"(w[2]), [d] "r"(w[3]), [h] "r"(heap), [s] "r"(stack) \
    : "x0", "x1", "x19", "x20", "x21", "x22", "x23", "x24", "lr", "memory", "cc"

__attribute__((noinline)) static void go(const char *kind) {
    volatile char stack[33]; char *heap = calloc(1, 33); uint64_t w[4];
    NSData *d = [NSData dataWithContentsOfFile:[NSBundle.mainBundle pathForResource:@"marker" ofType:@"txt"]];
    if (d.length != 32) { fprintf(stderr, "crashtest: no marker\n"); _exit(9); }
    memcpy(heap, d.bytes, 32); for (int i = 0; i < 33; i++) stack[i] = heap[i]; memcpy(w, heap, 32);
    say_handlers("at the crash");
    fprintf(stderr, "crashtest: %s now\n", kind);
    if (!strcmp(kind, "bloodtrap")) {
        uint64_t v = vulti_ios_crashtest(1, (const uint8_t *)heap, 32);
        const char *msg = blood_last_trap_msg(); char want[32]; snprintf(want, sizeof want, "%u", (unsigned)(uint8_t)heap[0] + 100);
        // Says only whether the message holds the number made from the marked byte; the message itself is not printed.
        fprintf(stderr, "crashtest: blood trap returned %llu, code %d, message %zu bytes, number made from the marked byte in it: %s\n",
                (unsigned long long)v, blood_last_trap_code(), msg ? strlen(msg) : 0, msg && strstr(msg, want) ? "FOUND" : "NOT FOUND");
        if (msg) { char *shape = strdup(msg); char *at = strstr(shape, want); if (at) memset(at, 'N', strlen(want)); fprintf(stderr, "crashtest: message shape: %s\n", shape); }
        say_handlers("after the trap");
        fprintf(stderr, "crashtest: still running after the trap\n");
        _exit(0);
    }
    if (!strcmp(kind, "bloodsegv")) { vulti_ios_crashtest(2, (const uint8_t *)heap, 32); fprintf(stderr, "crashtest: returned\n"); _exit(0); }
    vulti_ios_crashtest(0, (const uint8_t *)heap, 32);
    if (!strcmp(kind, "segv")) __asm__ volatile(LOAD "mov x1, #16\n ldr x0, [x1]\n" ARGS);
    if (!strcmp(kind, "trap")) __asm__ volatile(LOAD "brk #1\n" ARGS);
    if (!strcmp(kind, "abrt")) __asm__ volatile(LOAD "bl _abort\n" ARGS);
    if (!strcmp(kind, "fatal")) __asm__ volatile(LOAD "bl _vb_ct_fatal\n" ARGS);
    if (!strcmp(kind, "exc")) @throw [NSException exceptionWithName:@"VBTest" reason:@"a fixed reason" userInfo:nil];
    fprintf(stderr, "crashtest: no crash (%d)\n", stack[32]);
}

__attribute__((constructor)) static void vb_ct_begin(void) {
    const char *kind = getenv("VB_CT_KIND"), *mode = getenv("VB_CT_MODE") ?: "plain";
    if (!kind) return;
    say_handlers("at launch, before ours");
    if (strstr(mode, "handlers")) {
        struct sigaction a; memset(&a, 0, sizeof a); a.sa_handler = only_exit; sigemptyset(&a.sa_mask);
        for (int i = 0; i < 6; i++) sigaction(Sig[i], &a, NULL);
        NSSetUncaughtExceptionHandler(exc_exit);
    }
    double after = getenv("VB_CT_AFTER") ? atof(getenv("VB_CT_AFTER")) : 6;
    char *k = strdup(kind);
    __block BOOL once = NO;
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) {
        (void)n; if (once) return; once = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(after * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ go(k); });
    }];
}
