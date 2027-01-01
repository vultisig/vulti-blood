/* wire.c: a kernel without netem has no slow network; this is one. It opens a TUN device in each of three network namespaces and carries IPv4 packets between them, each
 * kept back by a fixed time: two devices (198.51.100.2 and .66, whose /26 each is) and
 * the relays (.128/25), addresses that are nobody's (RFC 5737). In order, none lost, no limit to the rate but this program's.
 *     cc -O2 -o wire wire.c;  wire A_B_US D_R_US NETNS_A NETNS_B NETNS_R        one way each, in microseconds; a file of a namespace: /proc/PID/ns/net or /run/netns/NAME
 * Each device's queue holds 64 MB of packets; more are dropped, and said at the end (SIGTERM). Says "up" once the three devices are there. */
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <fcntl.h>
#include <linux/if_tun.h>
#include <net/if.h>
#include <poll.h>
#include <sched.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <sys/timerfd.h>
#include <time.h>
#include <unistd.h>
#define SLOTS 65536
struct pkt { unsigned long long at; unsigned short n; unsigned char b[1600]; };
struct q { struct pkt *p; unsigned head, tail; } line[3][3];
static unsigned long long dropped, passed; static volatile int stop;
static void quit(int s) { (void)s; stop = 1; }
/* SIGUSR1: the cable is pulled, and put back: what is sent meanwhile is lost. */
static volatile int cut; static void pull(int s) { (void)s; cut = !cut; }
static unsigned long long us(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1000000ull + t.tv_nsec / 1000; }
static void die(const char *w) { perror(w); exit(1); }
static int tun(const char *ns, const char *ip) {
    int n = open(ns, O_RDONLY); if (n < 0 || setns(n, CLONE_NEWNET)) die(ns); close(n);
    int f = open("/dev/net/tun", O_RDWR | O_NONBLOCK); if (f < 0) die("tun");
    struct ifreq r = {0}; r.ifr_flags = IFF_TUN | IFF_NO_PI; strcpy(r.ifr_name, "wire0"); if (ioctl(f, TUNSETIFF, &r)) die("TUNSETIFF");
    int s = socket(AF_INET, SOCK_DGRAM, 0); struct sockaddr_in *a = (void *)&r.ifr_addr;
    a->sin_family = AF_INET; inet_pton(AF_INET, ip, &a->sin_addr); if (ioctl(s, SIOCSIFADDR, &r)) die("addr");
    inet_pton(AF_INET, "255.255.255.0", &a->sin_addr); if (ioctl(s, SIOCSIFNETMASK, &r)) die("mask");
    r.ifr_mtu = 1500; if (ioctl(s, SIOCSIFMTU, &r)) die("mtu"); r.ifr_qlen = 20000; if (ioctl(s, SIOCSIFTXQLEN, &r)) die("qlen");
    r.ifr_flags = IFF_UP | IFF_RUNNING; if (ioctl(s, SIOCSIFFLAGS, &r)) die("up");
    close(s); return f;
}
int main(int c, char **v) {
    if (c != 6) return 2;
    unsigned long ab = atol(v[1]), dr = atol(v[2]); const char *ip[3] = {"198.51.100.2", "198.51.100.66", "198.51.100.130"}; int fd[3];
    for (int i = 0; i < 3; i++) { fd[i] = tun(v[3 + i], ip[i]); for (int k = 0; k < 3; k++) if (!(line[i][k].p = malloc(SLOTS * sizeof(struct pkt)))) die("memory"); }
    unsigned long narrow = getenv("NARROW") ? atol(getenv("NARROW")) : 0; unsigned long long free_at[3] = {0};
    int t = timerfd_create(CLOCK_MONOTONIC, TFD_NONBLOCK); signal(SIGTERM, quit); signal(SIGINT, quit); signal(SIGUSR1, pull); puts("up"); fflush(stdout);
    while (!stop) {
        unsigned long long now = us(), next = now + 1000000; int any = 0;
        for (int i = 0; i < 3; i++) for (int j = 0; j < 256; j++) {
            unsigned char b[1600]; int n = read(fd[i], b, sizeof b); if (n <= 0) break; any = 1; if (cut) continue;
            if (n < 20 || b[0] >> 4 != 4 || b[16] != 198 || b[17] != 51 || b[18] != 100) continue;
            int k = b[19] >= 128 ? 2 : b[19] >> 6; if (k == i) continue;
            struct q *q = &line[i][k]; if (q->tail - q->head == SLOTS) { dropped++; continue; }
            struct pkt *p = &q->p[q->tail++ % SLOTS]; unsigned long long at = us();
            /* NARROW=KB a second: what leaves the relays for one device goes no faster, packet after packet. */
            if (narrow && i == 2) { if (free_at[k] < at) free_at[k] = at; free_at[k] += n * 1000ull / narrow; at = free_at[k]; }
            p->at = at + (i == 2 || k == 2 ? dr : ab); p->n = n; memcpy(p->b, b, n);
        }
        now = us();
        for (int i = 0; i < 3; i++) for (int k = 0; k < 3; k++) { struct q *q = &line[i][k];
            while (q->head != q->tail) { struct pkt *p = &q->p[q->head % SLOTS]; if (p->at > now) { if (p->at < next) next = p->at; break; }
                if (write(fd[k], p->b, p->n) < 0) dropped++; else passed++;
                q->head++; } }
        if (any) continue;
        struct itimerspec w = {{0, 0}, {next / 1000000, next % 1000000 * 1000}}; timerfd_settime(t, TFD_TIMER_ABSTIME, &w, 0);
        struct pollfd p[4] = {{fd[0], POLLIN, 0}, {fd[1], POLLIN, 0}, {fd[2], POLLIN, 0}, {t, POLLIN, 0}}; poll(p, 4, -1);
        unsigned long long x; if (read(t, &x, 8)) {}
    }
    printf("wire: %llu packets, %llu dropped\n", passed, dropped); return 0;
}
