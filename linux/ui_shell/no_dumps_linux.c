// Decision 63: when the program fails nothing of its memory is written out. In the app and in its two helpers, before `main`.
// A limit of 1 and not 0: a core shorter than a page is never written to a file, and 1 is the one value at which the kernel starts no
// program for the dump either (systemd-coredump, apport), where at 0 it hands them the whole of it (checks/linux/dumps.py).
// Not PR_SET_DUMPABLE: it takes /proc/self from this account too, by which the desktop's portals know who asks.
#include <fcntl.h>
#include <sys/resource.h>
#include <unistd.h>

__attribute__((constructor)) static void no_dumps(void) {
    struct rlimit r;
    if (getrlimit(RLIMIT_CORE, &r)) return;
    // With a hard limit of 0 it cannot be 1, and stays at 0: no file, and what a dump program gets then is the machine's own rule.
    r.rlim_cur = r.rlim_max < 1 ? r.rlim_max : 1;
    setrlimit(RLIMIT_CORE, &r);
}

// The runtime writes why it ended, with the values at hand, to standard error, and a desktop keeps that of what it starts in the
// system's journal. In a terminal a person sees it, and nobody keeps it.
void vulti_linux_no_journal(void) {
    if (isatty(2)) return;
    int none = open("/dev/null", O_WRONLY | O_CLOEXEC);
    if (none < 0) { close(2); return; }
    if (none != 2) { dup2(none, 2); close(none); }
}
