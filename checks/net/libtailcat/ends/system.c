/* A system with the interfaces of ENDS_FILE (main.go says how: text), one case for each call of getifaddrs: loaded before the program. As Linux lays them out. */
#include <arpa/inet.h>
#include <ifaddrs.h>
#include <netinet/in.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static FILE *f;
struct one { struct ifaddrs a; char name[64]; struct sockaddr_storage ip, mask; };

static void put(struct sockaddr_storage *s, int six, const unsigned char *b) {
    s->ss_family = six ? AF_INET6 : AF_INET;
    if (six) memcpy(&((struct sockaddr_in6 *)s)->sin6_addr, b, 16); else memcpy(&((struct sockaddr_in *)s)->sin_addr, b, 4);
}
int getifaddrs(struct ifaddrs **out) {
    char l[256], at[128];
    int bits;
    struct ifaddrs **end = out;
    *out = NULL;
    if (!f && !(f = fopen(getenv("ENDS_FILE"), "r"))) return -1;
    while (fgets(l, sizeof l, f) && l[0] != '\n') {
        struct one *o = calloc(1, sizeof *o);
        unsigned char b[16], m[16] = {0};
        if (sscanf(l, "%63s %u %127[^/]/%d", o->name, &o->a.ifa_flags, at, &bits) != 4) abort();
        int six = !!strchr(at, ':');
        if (inet_pton(six ? AF_INET6 : AF_INET, at, b) != 1) abort();
        for (int i = 0; i < bits; i++) m[i / 8] |= 0x80 >> i % 8;
        put(&o->ip, six, b), put(&o->mask, six, m);
        o->a.ifa_name = o->name, o->a.ifa_addr = (void *)&o->ip, o->a.ifa_netmask = (void *)&o->mask;
        *end = &o->a, end = &o->a.ifa_next;
        /* The system tells some without an address too. */
        struct one *n = calloc(1, sizeof *n);
        n->a = (struct ifaddrs){.ifa_name = o->a.ifa_name, .ifa_flags = o->a.ifa_flags};
        *end = &n->a, end = &n->a.ifa_next;
    }
    return 0;
}
void freeifaddrs(struct ifaddrs *a) { while (a) { struct ifaddrs *n = a->ifa_next; free(a); a = n; } }
