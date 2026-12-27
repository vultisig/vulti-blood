/* IPv6 where the kernel has none, for six.py: loaded before the library (LD_PRELOAD), it carries sockets of IPv6 over IPv4 ones. The address
 * 2001:db8::A.B.C.D:7777:7777 (the IPv4 in bytes 8 to 11) stands for A.B.C.D; any other cannot be reached. SIX_IP: this program's own.
 * SIX_NO4=1: UDP by IPv4 goes nowhere. SIX_NONE=1: no IPv6 either, as here. SIX_UNTOLD=1: the system does not list its IPv6 address. SIX_LOG: a file for where UDP by IPv4 was sent. */
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <netinet/in.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

static char six[65536];
#define REAL(ret, name, ...) static ret (*real)(__VA_ARGS__); if (!real) real = dlsym(RTLD_NEXT, name)

static int down(const struct sockaddr *a, struct sockaddr_in *b) {
    const struct sockaddr_in6 *s = (const void *)a;
    static const unsigned char head[8] = {0x20, 1, 0xd, 0xb8}, tail[4] = {0x77, 0x77, 0x77, 0x77};
    memset(b, 0, sizeof *b);
    b->sin_family = AF_INET;
    b->sin_port = s->sin6_port;
    if (!memcmp(&s->sin6_addr, &in6addr_any, 16)) { b->sin_addr.s_addr = inet_addr(getenv("SIX_IP")); return 0; }
    if (memcmp(s->sin6_addr.s6_addr, head, 8) || memcmp(s->sin6_addr.s6_addr + 12, tail, 4)) { errno = ENETUNREACH; return -1; }
    memcpy(&b->sin_addr, s->sin6_addr.s6_addr + 8, 4);
    return 0;
}

static void lift(const struct sockaddr_in *b, struct sockaddr *a, socklen_t *n) {
    struct sockaddr_in6 s = {.sin6_family = AF_INET6, .sin6_port = b->sin_port};
    s.sin6_addr.s6_addr[0] = 0x20, s.sin6_addr.s6_addr[1] = 1, s.sin6_addr.s6_addr[2] = 0xd, s.sin6_addr.s6_addr[3] = 0xb8;
    memcpy(s.sin6_addr.s6_addr + 8, &b->sin_addr, 4);
    memset(s.sin6_addr.s6_addr + 12, 0x77, 4);
    memcpy(a, &s, *n < sizeof s ? *n : sizeof s);
    *n = sizeof s;
}

/* One more address, ahead of the system's: this program's, if it has IPv6. */
int getifaddrs(struct ifaddrs **p) {
    REAL(int, "getifaddrs", struct ifaddrs **);
    static __thread struct ifaddrs mine;
    static __thread struct sockaddr_in6 at;
    socklen_t n = sizeof at;
    struct sockaddr_in b = {.sin_family = AF_INET, .sin_addr.s_addr = inet_addr(getenv("SIX_IP"))};
    if (real(p)) return -1;
    if (getenv("SIX_NONE") || getenv("SIX_UNTOLD")) return 0;
    lift(&b, (void *)&at, &n);
    mine = (struct ifaddrs){.ifa_next = *p, .ifa_name = "six0", .ifa_flags = IFF_UP, .ifa_addr = (void *)&at};
    *p = &mine;
    return 0;
}
void freeifaddrs(struct ifaddrs *p) {
    REAL(void, "freeifaddrs", struct ifaddrs *);
    real(p && p->ifa_name && !strcmp(p->ifa_name, "six0") ? p->ifa_next : p);
}
int socket(int d, int t, int p) {
    REAL(int, "socket", int, int, int);
    if (d == AF_INET6 && getenv("SIX_NONE")) { errno = EAFNOSUPPORT; return -1; }
    int fd = real(d == AF_INET6 ? AF_INET : d, t, p);
    if (fd >= 0) six[fd] = d == AF_INET6;
    return fd;
}
int bind(int fd, const struct sockaddr *a, socklen_t n) {
    REAL(int, "bind", int, const struct sockaddr *, socklen_t);
    struct sockaddr_in b;
    if (!six[fd]) return real(fd, a, n);
    return down(a, &b) ? -1 : real(fd, (void *)&b, sizeof b);
}
int connect(int fd, const struct sockaddr *a, socklen_t n) {
    REAL(int, "connect", int, const struct sockaddr *, socklen_t);
    struct sockaddr_in b;
    if (!six[fd]) return real(fd, a, n);
    return down(a, &b) ? -1 : real(fd, (void *)&b, sizeof b);
}
int getsockname(int fd, struct sockaddr *a, socklen_t *n) {
    REAL(int, "getsockname", int, struct sockaddr *, socklen_t *);
    struct sockaddr_in b;
    socklen_t m = sizeof b;
    if (!six[fd]) return real(fd, a, n);
    if (real(fd, (void *)&b, &m)) return -1;
    lift(&b, a, n);
    return 0;
}
ssize_t sendto(int fd, const void *d, size_t len, int f, const struct sockaddr *a, socklen_t n) {
    REAL(ssize_t, "sendto", int, const void *, size_t, int, const struct sockaddr *, socklen_t);
    struct sockaddr_in b;
    if (!a) return real(fd, d, len, f, a, n);
    if (!six[fd]) {
        const char *log = getenv("SIX_LOG");
        if (log) {
            char t[64];
            int o = open(log, O_WRONLY | O_CREAT | O_APPEND, 0600), k = snprintf(t, sizeof t, "%s\n", inet_ntoa(((const struct sockaddr_in *)a)->sin_addr));
            if (write(o, t, k) < 0) abort();
            close(o);
        }
        if (getenv("SIX_NO4")) { errno = ENETUNREACH; return -1; }
        return real(fd, d, len, f, a, n);
    }
    return down(a, &b) ? -1 : real(fd, d, len, f, (void *)&b, sizeof b);
}
ssize_t recvfrom(int fd, void *d, size_t len, int f, struct sockaddr *a, socklen_t *n) {
    REAL(ssize_t, "recvfrom", int, void *, size_t, int, struct sockaddr *, socklen_t *);
    struct sockaddr_in b;
    socklen_t m = sizeof b;
    if (!six[fd] || !a) return real(fd, d, len, f, a, n);
    ssize_t r = real(fd, d, len, f, (void *)&b, &m);
    if (r >= 0) lift(&b, a, n);
    return r;
}
