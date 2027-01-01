// The end of a session, a shutdown, or any other program's `kill`: Linux says it by a signal, and a program that takes no notice of it is gone at once. Here the
// first one is told to the window, which locks the vault as it does for sleep; then the program ends as it would have. A second one ends it at once.
// A handler and not a blocked signal: what the app starts would inherit that.
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <unistd.h>

static int g_ways[2] = { -1, -1 };

static void came(int which) {
    int before = errno;
    unsigned char b = (unsigned char)which;
    ssize_t n = write(g_ways[1], &b, 1); (void)n;
    errno = before;
}

// On the thread that then waits. 0: it cannot be heard, and all stays as it was.
uint64_t vulti_linux_hear_ending(void) {
    if (pipe2(g_ways, O_CLOEXEC)) return 0;
    fcntl(g_ways[1], F_SETFL, O_NONBLOCK);
    struct sigaction a = { .sa_handler = came, .sa_flags = SA_RESTART | SA_RESETHAND };
    sigemptyset(&a.sa_mask);
    // One that whoever started the app has it take no notice of stays so (nohup).
    int all[] = { SIGTERM, SIGHUP, SIGINT };
    for (int i = 0; i < 3; i++) { struct sigaction was; if (!sigaction(all[i], NULL, &was) && was.sa_handler == SIG_DFL) sigaction(all[i], &a, NULL); }
    return 1;
}

// Waits for it: its number.
uint64_t vulti_linux_ending(void) {
    unsigned char b = 0;
    for (;;) { ssize_t n = read(g_ways[0], &b, 1); if (n == 1) return b; if (n == 0 || errno != EINTR) return 0; }
}

// Ends the program by that signal, so that whoever sent it sees that it was heeded.
void vulti_linux_end_by(uint64_t which) { signal((int)which, SIG_DFL); kill(getpid(), (int)which); }
