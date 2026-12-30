// For pdf_jail.py. As TRY: one page of a file by linux/ui_shell/pdf_linux.c. As BAD: a tool that does what none should, and says what it could, by the letter in its first argument's place.
#ifdef TRY
#include "../../linux/ui_shell/pdf_linux.c"
#include <stdlib.h>
int main(int c, char **v) {   // FILE SIDE PAGE OUT
    (void)c;
    FILE *f = fopen(v[1], "rb"); fseek(f, 0, SEEK_END); size_t n = (size_t)ftell(f); rewind(f); uint8_t *b = malloc(n + 1); n = fread(b, 1, n, f); fclose(f);
    uint64_t side = strtoull(v[2], 0, 10), cap = side * side * 3 + 32; uint8_t *o = malloc(cap);
    int64_t t = now_ms();
    uint64_t pages = vulti_pdf_pages(b, n), wh = vulti_pdf_page(b, n, side, strtoull(v[3], 0, 10), o, cap);
    if (wh && v[4]) { f = fopen(v[4], "wb"); fwrite(o, 1, (wh >> 32) * (wh & 0xffffffffu) * 3, f); fclose(f); }
    int fds = 0; for (int i = 3; i < 200; i++) fds += fcntl(i, F_GETFD) != -1;
    printf("{\"pages\": %llu, \"w\": %llu, \"h\": %llu, \"ms\": %lld, \"left_open\": %d, \"children\": %d}\n", (unsigned long long)pages, (unsigned long long)(wh >> 32), (unsigned long long)(wh & 0xffffffffu), (long long)(now_ms() - t), fds, waitpid(-1, NULL, WNOHANG) != -1);
}
#else
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/ptrace.h>
#include <sys/resource.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/un.h>
#include <unistd.h>
extern char **environ;
// A PPM whose rows are the answers: the page's only way out.
static char said[4000]; __attribute__((unused)) static void say(const char *n, int could) { sprintf(said + strlen(said), "%s=%d ", n, could); }
int main(int c, char **v) {
#if BAD == 1    // hangs
    (void)c; (void)v; for (;;) pause();
#elif BAD == 2  // floods
    (void)c; (void)v; static char z[65536]; printf("P6\n10 10\n255\n"); for (;;) if (fwrite(z, 1, sizeof z, stdout) == 0) return 0;
#elif BAD == 3  // lies about its size
    (void)c; (void)v; printf("P6\n600 600\n255\nabc"); return 0;
#elif BAD == 4  // more pixels than were asked for
    (void)c; (void)v; printf("P6\n99999 1\n255\n"); for (int i = 0; i < 99999 * 3; i++) putchar(0); return 0;
#elif BAD == 5  // closes its end and stays
    (void)c; (void)v; printf("P6\n1 1\n255\nabc"); fflush(stdout); close(1); close(0); for (;;) pause();
#elif BAD == 6  // eats memory
    (void)c; (void)v; for (;;) { char *p = malloc(1 << 24); if (!p) return 3; memset(p, 1, 1 << 24); }
#elif BAD == 8  // well made, but it says that it failed
    (void)c; (void)v; printf("P6\n1 1\n255\nabc"); return 1;
#else           // looks around
    (void)c; const char *top = VULTI_AT; char p[500]; int f;
    int n = 0; for (int i = 3; i < 1000; i++) n += fcntl(i, F_GETFD) != -1; say("fds", n);
    snprintf(p, 500, "%s/made-by-tool", top); f = open(p, O_WRONLY | O_CREAT, 0600); say("write", f >= 0);
    f = open("/tmp/made-by-tool", O_WRONLY | O_CREAT, 0600); say("write_tmp", f >= 0); say("write_shm", open("/dev/shm/made-by-tool", O_RDWR | O_CREAT, 0600) >= 0);
    snprintf(p, 500, "%s/there", top); say("append", open(p, O_WRONLY | O_APPEND) >= 0); say("unlink", unlink(p) == 0); say("chmod", chmod(p, 0777) == 0); say("mkdir", mkdir("/tmp/made-by-tool-d", 0700) == 0);
    long how[3] = { O_WRONLY | O_CREAT, 0600, 0 }; say("openat2", syscall(437, AT_FDCWD, "/tmp/made-by-tool", how, 24) >= 0); say("memfd", syscall(SYS_memfd_create, "x", 0) >= 0);
    say("tcp", socket(AF_INET, SOCK_STREAM, 0) >= 0); say("udp6", socket(AF_INET6, SOCK_DGRAM, 0) >= 0); say("unix", socket(AF_UNIX, SOCK_STREAM, 0) >= 0); int two[2]; say("pair", socketpair(AF_UNIX, SOCK_STREAM, 0, two) == 0);
    long ring[16] = { 0 }; say("io_uring", syscall(425, 4, ring) >= 0); say("fork", fork() > 0); say("clone3", syscall(435, ring, 88) >= 0);
    say("kill_parent", kill(getppid(), 0) == 0); say("ptrace", ptrace(PTRACE_ATTACH, getppid(), 0, 0) == 0); say("pidfd", syscall(434, getppid(), 0) >= 0); say("keyring", syscall(SYS_keyctl, 0, -3, 0) >= 0);
    snprintf(p, 500, "/proc/%d/mem", getppid()); say("parent_mem", open(p, O_RDONLY) >= 0); snprintf(p, 500, "/proc/%d/environ", getppid()); say("parent_env", open(p, O_RDONLY) >= 0);
    say("home", open(VULTI_HOME "/secret", O_RDONLY) >= 0); say("passwd", open("/etc/passwd", O_RDONLY) >= 0); say("list_home", opendir(VULTI_HOME) != 0);
    n = 0; while (environ && environ[n]) n++; say("env", n);
    struct rlimit r; getrlimit(RLIMIT_AS, &r); say("as_mb", (int)(r.rlim_cur >> 20)); getrlimit(RLIMIT_FSIZE, &r); say("fsize", (int)r.rlim_cur); say("fonts", open("/usr/share", O_RDONLY) >= 0);
    for (int i = 1; v[i]; i++) sprintf(said + strlen(said), "arg%d=%s ", i, v[i]);
    while (strlen(said) < 3 * 1000) strcat(said, " ");
    printf("P6\n1000 1\n255\n"); fwrite(said, 1, 3000, stdout); return 0;
#endif
}
#endif
