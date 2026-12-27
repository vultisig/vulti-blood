/* What the Linux calls do and do not do. Run as an ordinary user, in a folder it can write:
 * exec resets dumpable; RLIMIT_CORE 0 stops a core file; dumpable 0 stops a same-user process reading memory. */
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/prctl.h>
#include <sys/ptrace.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <unistd.h>
static void crash_child(int limit0) {
    if (!fork()) {
        struct rlimit r = {limit0 ? 0 : RLIM_INFINITY, limit0 ? 0 : RLIM_INFINITY};
        setrlimit(RLIMIT_CORE, &r);
        raise(SIGSEGV);
        _exit(0);
    }
    int st = 0;
    wait(&st);
    printf("RLIMIT_CORE %s: killed by %d, core dumped %s\n", limit0 ? "0" : "unlimited", WTERMSIG(st), WCOREDUMP(st) ? "yes" : "no");
    fflush(stdout);
}
static void peek(int dumpable) {
    int p[2], q[2];
    if (pipe(p) || pipe(q)) exit(2);
    pid_t c = fork();
    if (!c) {
        prctl(PR_SET_DUMPABLE, dumpable);
        if (write(p[1], "x", 1) != 1) _exit(2);
        char b;
        if (read(q[0], &b, 1) != 1) _exit(2);
        _exit(0);
    }
    char b, path[64];
    if (read(p[0], &b, 1) != 1) exit(2);
    snprintf(path, sizeof path, "/proc/%d/mem", c);
    int fd = open(path, O_RDONLY);
    char exe[256];
    snprintf(path, sizeof path, "/proc/%d/exe", c);
    int seen = readlink(path, exe, sizeof exe) > 0;
    long a = ptrace(PTRACE_ATTACH, c, 0, 0);
    printf("dumpable %d, same user: open mem %s, ptrace attach %s, read its /proc exe link %s\n", dumpable, fd >= 0 ? "allowed" : strerror(errno), a == 0 ? "allowed" : "refused", seen ? "allowed" : "refused");
    fflush(stdout);
    kill(c, SIGKILL);
    waitpid(c, 0, 0);
}
int main(int argc, char **argv) {
    if (argc > 1) {
        printf("after exec: dumpable %d (was 0 before it)\n", prctl(PR_GET_DUMPABLE));
        return 0;
    }
    crash_child(0);
    crash_child(1);
    peek(1);
    peek(0);
    prctl(PR_SET_DUMPABLE, 0);
    execl("/proc/self/exe", argv[0], "again", (char *)0);
    return 2;
}
