// A PDF's page by the system's poppler-utils, as a process of its own: the parser of a file that anybody may have made is never in the process that holds the
// open vault. The file goes in and the pixels come out through pipes; nothing is written.
//
// What the child may do, set before the tool is started and kept by it for good (PR_SET_NO_NEW_PRIVS):
//   - its environment is empty, its arguments are numbers of ours, and it has no descriptor but its three;
//   - a seccomp filter refuses every call that makes a socket, opens a file for writing, changes a file or folder, starts a process, looks into or signals another
//     one, or asks the kernel's keyring. Without the filter it is not started. This is what keeps it off the network, on every kernel since 3.17;
//   - where the kernel has Landlock (5.13), it can read nothing but the system's programs, libraries and fonts: not the person's files;
//   - its memory, processor time and the size of a file are limited, and the clock on the wall ends it.
// Not a network namespace: Ubuntu 24.04 and others keep those from programs without rights.
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <linux/audit.h>
#include <linux/filter.h>
#include <linux/seccomp.h>
#include <poll.h>
#include <signal.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/socket.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#ifndef VULTI_PDF_PAGE
#define VULTI_PDF_PAGE "/usr/bin/pdftoppm"
#define VULTI_PDF_ABOUT "/usr/bin/pdfinfo"
#endif
#ifndef VULTI_PDF_WAIT_MS
#define VULTI_PDF_WAIT_MS 10000
#endif

#if defined(__x86_64__)
#define ARCH AUDIT_ARCH_X86_64
#elif defined(__aarch64__)
#define ARCH AUDIT_ARCH_AARCH64
#endif

#define NO(n) BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, (n), 0, 1), BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | EPERM)
#define GONE(n) BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, (n), 0, 1), BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | ENOSYS)
#define ARG(i) ((uint32_t)(offsetof(struct seccomp_data, args) + 8u * (i)))   // its low half: both kinds of machine here are little endian
#define WRITES (O_WRONLY | O_RDWR | O_CREAT | O_TRUNC)

static const struct sock_filter jail[] = {
    BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, arch)),
    BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, ARCH, 1, 0), BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_KILL_PROCESS),
    BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, nr)),
#ifdef __x86_64__
    // The x32 calls, by other numbers.
    BPF_JUMP(BPF_JMP | BPF_JGE | BPF_K, 0x40000000u, 0, 1), BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_KILL_PROCESS),
    NO(__NR_creat), NO(__NR_mkdir), NO(__NR_rmdir), NO(__NR_unlink), NO(__NR_rename), NO(__NR_link), NO(__NR_symlink), NO(__NR_mknod), NO(__NR_chmod), NO(__NR_chown),
    NO(__NR_lchown), NO(__NR_utime), NO(__NR_utimes), NO(__NR_futimesat), NO(__NR_fork), NO(__NR_vfork),
    // `open`: its flags are the second argument.
    BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, __NR_open, 0, 5), BPF_STMT(BPF_LD | BPF_W | BPF_ABS, ARG(1)),
    BPF_JUMP(BPF_JMP | BPF_JSET | BPF_K, WRITES, 0, 1), BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | EACCES), BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW), BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW),
#endif
    BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, __NR_openat, 0, 4), BPF_STMT(BPF_LD | BPF_W | BPF_ABS, ARG(2)),
    BPF_JUMP(BPF_JMP | BPF_JSET | BPF_K, WRITES, 0, 1), BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | EACCES), BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW),
    // Threads alone: what `clone` is asked for is its first argument.
    BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, __NR_clone, 0, 4), BPF_STMT(BPF_LD | BPF_W | BPF_ABS, ARG(0)),
    BPF_JUMP(BPF_JMP | BPF_JSET | BPF_K, 0x00010000u /* CLONE_THREAD */, 1, 0), BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | EPERM), BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW),
    // Their arguments lie in memory, which a filter does not see: a C library without them takes the calls above.
    GONE(435 /* clone3 */), GONE(437 /* openat2 */),
    NO(__NR_socket), NO(__NR_socketpair), NO(__NR_connect), NO(__NR_bind), NO(__NR_listen), NO(__NR_accept), NO(__NR_accept4), NO(425 /* io_uring_setup */), NO(426), NO(427),
    NO(__NR_mkdirat), NO(__NR_unlinkat), NO(__NR_renameat), NO(__NR_renameat2), NO(__NR_linkat), NO(__NR_symlinkat), NO(__NR_mknodat), NO(__NR_fchmod), NO(__NR_fchmodat), NO(__NR_fchown),
    NO(__NR_fchownat), NO(__NR_truncate), NO(__NR_ftruncate), NO(__NR_fallocate), NO(__NR_utimensat), NO(__NR_setxattr), NO(__NR_lsetxattr), NO(__NR_fsetxattr), NO(__NR_removexattr),
    NO(__NR_ptrace), NO(__NR_process_vm_readv), NO(__NR_process_vm_writev), NO(__NR_kill), NO(__NR_tkill), NO(__NR_tgkill), NO(__NR_rt_sigqueueinfo), NO(424 /* pidfd_send_signal */),
    NO(434 /* pidfd_open */), NO(438 /* pidfd_getfd */), NO(__NR_add_key), NO(__NR_request_key), NO(__NR_keyctl), NO(__NR_bpf), NO(__NR_perf_event_open), NO(__NR_userfaultfd),
    NO(__NR_mount), NO(__NR_umount2), NO(__NR_unshare), NO(__NR_setns), NO(__NR_chroot), NO(__NR_pivot_root), NO(__NR_open_by_handle_at), NO(__NR_shmget), NO(__NR_msgget), NO(__NR_semget),
    NO(__NR_mq_open), NO(__NR_memfd_create), NO(__NR_execveat),
    BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW),
};

// Landlock by its numbers: the C library has no calls for it, and older headers no names.
struct rules { uint64_t fs; };
struct __attribute__((packed)) under { uint64_t allowed; int32_t folder; };
#define L_EXEC 1ull
#define L_READ 4ull
#define L_LIST 8ull
#define L_ALL 0x1fffull   // the thirteen rights of its first version

static void only_the_system(void) {
    struct rules r = { L_ALL };
    int set = (int)syscall(444, &r, sizeof r, 0);
    if (set < 0) return;
    static const char *const may[] = { "/usr", "/lib", "/lib64", "/etc/fonts", "/etc/ld.so.cache", "/var/cache/fontconfig", "/dev/null", "/dev/urandom",
#ifdef VULTI_PDF_ALSO
        VULTI_PDF_ALSO,   // where the check's stand-in lies
#endif
    };
    for (unsigned i = 0; i < sizeof may / sizeof *may; i++) {
        int f = open(may[i], O_PATH | O_CLOEXEC);
        if (f < 0) continue;
        struct under u = { i < 3 || i > 7 ? L_EXEC | L_READ | L_LIST : i == 4 || i > 5 ? L_READ : L_READ | L_LIST, f };
        syscall(445, set, 1, &u, 0);
        close(f);
    }
    syscall(446, set, 0);
    close(set);
}

static void limit(int what, rlim_t to) { struct rlimit r = { to, to }; setrlimit(what, &r); }

// Between fork and exec: calls of the kernel alone, for another thread may have held any lock.
static _Noreturn void tool(const char *path, char *const argv[], int in, int out, pid_t parent) {
    static char *const nothing[] = { NULL };
    int none = open("/dev/null", O_WRONLY);
    in = fcntl(in, F_DUPFD, 10); out = fcntl(out, F_DUPFD, 10); none = fcntl(none, F_DUPFD, 10);
    if (in < 0 || out < 0 || none < 0 || dup2(in, 0) < 0 || dup2(out, 1) < 0 || dup2(none, 2) < 0) _exit(127);
    if (syscall(436 /* close_range */, 3u, ~0u, 0u) != 0) for (int i = 3; i < 65536; i++) close(i);
    sigset_t all; sigemptyset(&all); sigprocmask(SIG_SETMASK, &all, NULL);
    signal(SIGPIPE, SIG_DFL);
    prctl(PR_SET_PDEATHSIG, SIGKILL);
    if (getppid() != parent) _exit(127);
    if (chdir("/")) _exit(127);
    limit(RLIMIT_AS, 1u << 30); limit(RLIMIT_CPU, VULTI_PDF_WAIT_MS / 1000); limit(RLIMIT_FSIZE, 0); limit(RLIMIT_NOFILE, 64);
    limit(RLIMIT_CORE, 1);   // 1, not 0: no_dumps_linux.c
    if (prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0)) _exit(127);
    only_the_system();
    struct sock_fprog p = { sizeof jail / sizeof *jail, (struct sock_filter *)jail };
    if (prctl(PR_SET_SECCOMP, SECCOMP_MODE_FILTER, &p)) _exit(127);
    execve(path, argv, nothing);
    _exit(127);
}

static int64_t now_ms(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (int64_t)t.tv_sec * 1000 + t.tv_nsec / 1000000; }

// What the tool said, at most `cap` bytes; -1 where it failed, said more, or took too long.
static int64_t through(const char *path, char *const argv[], const uint8_t *pdf, uint64_t n, uint8_t *out, uint64_t cap) {
    int in[2], back[2];
    // A socket and not a pipe for the way in: a tool that ends early must not end this app by a signal.
    if (socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0, in)) return -1;
    if (pipe2(back, O_CLOEXEC)) { close(in[0]); close(in[1]); return -1; }
    pid_t me = getpid(), pid = fork();
    if (pid == 0) tool(path, argv, in[1], back[1], me);
    close(in[1]); close(back[1]);
    int64_t got = pid < 0 ? -1 : 0;
    uint64_t sent = 0;
    int64_t end = now_ms() + VULTI_PDF_WAIT_MS;
    if (got == 0) { fcntl(in[0], F_SETFL, O_NONBLOCK); fcntl(back[0], F_SETFL, O_NONBLOCK); }
    while (got >= 0) {
        int64_t left = end - now_ms();
        if (left <= 0) { got = -1; break; }
        struct pollfd p[2] = { { back[0], POLLIN, 0 }, { in[0], POLLOUT, 0 } };
        if (poll(p, in[0] >= 0 ? 2 : 1, (int)left) < 0 && errno != EINTR) { got = -1; break; }
        if (in[0] >= 0 && p[1].revents) {
            ssize_t w = sent < n ? send(in[0], pdf + sent, n - sent, MSG_NOSIGNAL) : 0;
            if (w > 0) sent += (uint64_t)w;
            // All of it is there, or the tool wants no more.
            if (sent == n || (w < 0 && errno != EAGAIN && errno != EINTR)) { close(in[0]); in[0] = -1; }
        }
        if (p[0].revents) {
            uint8_t more;
            ssize_t r = (uint64_t)got < cap ? read(back[0], out + got, cap - (uint64_t)got) : read(back[0], &more, 1);
            if (r == 0) break;
            if (r > 0 && (uint64_t)got == cap) { got = -1; break; }
            if (r > 0) got += r;
            else if (errno != EAGAIN && errno != EINTR) { got = -1; break; }
        }
    }
    if (in[0] >= 0) close(in[0]);
    close(back[0]);
    if (pid > 0) {
        // It closed its end, but may still be there: it has until the same moment.
        int st = 0;
        pid_t w;
        while ((w = waitpid(pid, &st, WNOHANG)) == 0 && got >= 0 && now_ms() < end) poll(NULL, 0, 5);
        if (w == 0) { kill(pid, SIGKILL); got = -1; while (waitpid(pid, &st, 0) < 0 && errno == EINTR) { } }
        if (w == pid && !(WIFEXITED(st) && WEXITSTATUS(st) == 0)) got = -1;
    }
    return got;
}

static uint64_t number(const uint8_t *b, uint64_t n, uint64_t *at) {
    while (*at < n && (b[*at] == ' ' || b[*at] == '\n')) (*at)++;
    uint64_t v = 0, from = *at;
    while (*at < n && b[*at] >= '0' && b[*at] <= '9' && *at - from < 9) v = v * 10 + (uint64_t)(b[(*at)++] - '0');
    return *at > from ? v : 0;
}

// How many pages it has; 0: none can be shown.
uint64_t vulti_pdf_pages(const uint8_t *pdf, uint64_t n) {
    uint8_t said[4096];
    char *argv[] = { "pdfinfo", "-", NULL };
    int64_t got = through(VULTI_PDF_ABOUT, argv, pdf, n, said, sizeof said);
    static const char key[] = "Pages:";
    uint64_t pages = 0;
    for (int64_t i = 0; i + (int64_t)sizeof key - 1 < got; i++) {
        if ((i == 0 || said[i - 1] == '\n') && !memcmp(said + i, key, sizeof key - 1)) { uint64_t at = (uint64_t)i + sizeof key - 1; pages = number(said, (uint64_t)got, &at); break; }
    }
    explicit_bzero(said, sizeof said);   // A file's title and author stand there too.
    return pages;
}

// Page `page`, from 0, its longer side `side` pixels: red, green, blue from the top into `out`, whose size and `out`'s own the caller made as large as that
// can be, and 32 more. Its width << 32 | its height; 0: none.
uint64_t vulti_pdf_page(const uint8_t *pdf, uint64_t n, uint64_t side, uint64_t page, uint8_t *out, uint64_t cap) {
    if (side == 0 || side > 4096 || page > 99999999 || cap != side * side * 3 + 32) return 0;
    char at[24], to[24];
    snprintf(at, sizeof at, "%llu", (unsigned long long)page + 1);
    snprintf(to, sizeof to, "%llu", (unsigned long long)side);
    char *argv[] = { "pdftoppm", "-q", "-f", at, "-l", at, "-scale-to", to, "-", NULL };
    int64_t got = through(VULTI_PDF_PAGE, argv, pdf, n, out, cap);
    if (got < 11 || out[0] != 'P' || out[1] != '6') return 0;
    uint64_t i = 2, w = number(out, (uint64_t)got, &i), h = number(out, (uint64_t)got, &i), most = number(out, (uint64_t)got, &i);
    if (w == 0 || h == 0 || w > side || h > side || most != 255 || i >= (uint64_t)got || out[i] != '\n' || (uint64_t)got - i - 1 != w * h * 3) return 0;
    memmove(out, out + i + 1, w * h * 3);
    return w << 32 | h;
}
