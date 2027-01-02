/* wire6.c: ../../net/two/wire4.c, whose ways can be cut while it runs: a kernel without netem has no slow network; this is one. It opens a TUN device in each of four or five network namespaces and carries IPv4 packets between them, each
 * kept back by a fixed time: three devices (198.51.100.2, .34 and .66, whose /27 each is) and
 * the relays (.128/25), addresses that are nobody's (RFC 5737). In order, none lost, no limit to the rate but this program's.
 *     cc -O2 -o wire6 wire6.c;  wire6 A_B_US D_R_US NETNS_A NETNS_B NETNS_C [NETNS_D] NETNS_R CUT      one way each, in microseconds; a file of a namespace: /proc/PID/ns/net or /run/netns/NAME
 * A file of 64 bytes may say what is cut, and is read for each packet: for device i (0 to 3) at 16 * i: 0 all of it, 1 tailcat's relay (.130), 2 iroh's (.131 to .134), 3 UDP, 4 to 6 what it
 * has with device 0 to 2, 9 with 3, 7 a packet of so many in 256 is lost, 8 its packets are kept back so many times 10 ms more, 10 no more than so many times 10 KB a second each way with each other device, 11 the same in KB (what is on its way then goes too as 0 is set). What is cut is dropped and nobody is told. Not 0: cut.
 * Each device's queue holds 64 MB of packets; more are dropped, and said at the end (SIGTERM). Says "up" once the four are there. */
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
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/timerfd.h>
#include <time.h>
#include <unistd.h>
#define SLOTS 32768
struct pkt { unsigned long long at; unsigned short n; unsigned char b[1600]; };
struct q { struct pkt *p; unsigned head, tail; unsigned long long clear; } line[5][5];
static unsigned long long dropped, passed, lost; static volatile int stop;
static void quit(int s) { (void)s; stop = 1; }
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
static const unsigned char *cut; static unsigned long long rnd = 88172645463325252ull;
#define SLOWED(i) (cut[16 * (i) + 11] ? cut[16 * (i) + 11] : 10u * cut[16 * (i) + 10])   // KB a second: a byte in so many ms
static int R; // the relays' place: after the devices
static int lot(void) { rnd ^= rnd << 13; rnd ^= rnd >> 7; rnd ^= rnd << 17; return rnd >> 32 & 255; }
// What device i says of a packet between it and `k`, whose address ends in `r`.
static int stops(int i, int k, unsigned char r, int udp) {
    if (!cut || i == R) return 0;
    const unsigned char *o = cut + 16 * i;
    return o[0] || (k == R && (r == 130 ? o[1] : o[2])) || (udp && o[3]) || (k < R && o[k < 3 ? 4 + k : 9]) || (o[7] && lot() < o[7]);
}
int main(int c, char **v) {
    if (c != 8 && c != 9) return 2;
    R = c - 5; { int f = open(v[c - 1], O_RDWR | O_CREAT, 0600); if (f < 0 || ftruncate(f, 64) || (cut = mmap(NULL, 64, PROT_READ, MAP_SHARED, f, 0)) == MAP_FAILED) die("cut"); }
    unsigned long ab = atol(v[1]), dr = atol(v[2]); const char *ip[5] = {"198.51.100.2", "198.51.100.34", "198.51.100.66", "198.51.100.98"}; ip[R] = "198.51.100.130"; int fd[5];
    for (int i = 0; i <= R; i++) { fd[i] = tun(v[3 + i], ip[i]); for (int k = 0; k <= R; k++) if (!(line[i][k].p = malloc(SLOTS * sizeof(struct pkt)))) die("memory"); }
    int t = timerfd_create(CLOCK_MONOTONIC, TFD_NONBLOCK); signal(SIGTERM, quit); signal(SIGINT, quit); puts("up"); fflush(stdout);
    while (!stop) {
        unsigned long long now = us(), next = now + 1000000; int any = 0;
        for (int i = 0; i <= R; i++) for (int j = 0; j < 256; j++) {
            unsigned char b[1600]; int n = read(fd[i], b, sizeof b); if (n <= 0) break; any = 1;
            if (n < 20 || b[0] >> 4 != 4 || b[16] != 198 || b[17] != 51 || b[18] != 100) continue;
            int k = b[19] >= 128 ? R : b[19] >> 5; if (k == i || (k < 4 && k > R)) continue;
            if (stops(i, k, b[19], b[9] == 17) || stops(k, i, b[15], b[9] == 17)) { lost++; continue; }
            struct q *q = &line[i][k]; if (q->tail - q->head == SLOTS) { dropped++; continue; }
            struct pkt *p = &q->p[q->tail++ % SLOTS]; unsigned a_ = cut && i < R ? SLOWED(i) : 0, b_ = cut && k < R ? SLOWED(k) : 0, rate = !a_ ? b_ : !b_ || a_ < b_ ? a_ : b_;
            unsigned long long at = us(); if (rate) { if (q->clear > at) at = q->clear; at += n * 1000ull / rate; q->clear = at; }
            p->at = at + (i == R || k == R ? dr : ab) + (cut ? 10000ull * ((i < R ? cut[16 * i + 8] : 0) + (k < R ? cut[16 * k + 8] : 0)) : 0); p->n = n; memcpy(p->b, b, n);
        }
        now = us();
        for (int i = 0; i <= R; i++) for (int k = 0; k <= R; k++) { struct q *q = &line[i][k];
            while (q->head != q->tail) { struct pkt *p = &q->p[q->head % SLOTS]; if (p->at > now) { if (p->at < next) next = p->at; break; }
                if (cut && ((i < R && SLOWED(i) && cut[16 * i]) || (k < R && SLOWED(k) && cut[16 * k]))) { lost++; q->head++; continue; }
                if (write(fd[k], p->b, p->n) < 0) dropped++; else passed++;
                q->head++; } }
        if (any) continue;
        struct itimerspec w = {{0, 0}, {next / 1000000, next % 1000000 * 1000}}; timerfd_settime(t, TFD_TIMER_ABSTIME, &w, 0);
        struct pollfd p[6]; for (int i = 0; i <= R; i++) p[i] = (struct pollfd){fd[i], POLLIN, 0}; p[R + 1] = (struct pollfd){t, POLLIN, 0}; poll(p, R + 2, -1);
        unsigned long long x; if (read(t, &x, 8)) {}
    }
    printf("wire: %llu packets, %llu cut, %llu dropped\n", passed, lost, dropped); return 0;
}
