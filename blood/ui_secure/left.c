// How often known test texts lie in a running program's writable memory. For a copy of an app with a test vault.
//   left <pid> <path of its program> < texts      one text a line, `name<TAB>text`, at least 6 bytes each
// Prints for each name how often it is there as UTF-8 and as UTF-16, never what lies there, and writes nothing down.
// It refuses a program at another path than the one given, and anything under /Applications: a real vault is no test.
// macOS: cc left.c -o left && codesign -s - --entitlements left.entitlements left; run with sudo. The app must be a
// build of your own without the hardened runtime. Linux: /proc, for trying the search itself.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#ifdef __APPLE__
#include <libproc.h>
#include <mach/mach.h>
#include <mach/mach_vm.h>
#include <sys/syslimits.h>
#else
#include <fcntl.h>
#include <limits.h>
#include <sys/types.h>
#endif

typedef struct { char name[64]; uint8_t b[2][512]; size_t n[2]; unsigned long found[2]; } Text;
static Text texts[32];
static int count;

static void look(const uint8_t *m, size_t n, size_t fresh) { // Hits that end before `fresh` were counted with the block before.
    for (int t = 0; t < count; t++) for (int k = 0; k < 2; k++) {
        size_t w = texts[t].n[k];
        for (size_t at = 0; at + w <= n;) {
            const uint8_t *p = memmem(m + at, n - at, texts[t].b[k], w);
            if (!p) break;
            at = (size_t)(p - m) + 1;
            if (at - 1 + w > fresh) texts[t].found[k]++;
        }
    }
}

enum { BLOCK = 1 << 20, OVER = 1024 };
typedef size_t (*Reader)(void *ctx, uint64_t at, uint8_t *out, size_t n);
static unsigned long long region(Reader r, void *ctx, uint64_t at, uint64_t end, uint8_t *buf) {
    unsigned long long seen = 0; size_t kept = 0;
    while (at < end) {
        size_t want = end - at < BLOCK ? (size_t)(end - at) : BLOCK, got = r(ctx, at, buf + kept, want);
        if (got == 0) { kept = 0; at += want; continue; }
        look(buf, kept + got, kept);
        seen += got; at += got;
        size_t all = kept + got; kept = all < OVER ? all : OVER;
        memmove(buf, buf + all - kept, kept);
    }
    return seen;
}

static int utf16(const uint8_t *s, size_t n, uint8_t *out, size_t *len) { // Little endian, basic plane only.
    size_t o = 0;
    for (size_t i = 0; i < n;) {
        uint32_t c = s[i]; int more = c < 0x80 ? 0 : (c >> 5) == 6 ? 1 : (c >> 4) == 14 ? 2 : -1;
        if (more < 0 || i + (size_t)more >= n || o + 2 > 512) return 0;
        if (more) c &= more == 1 ? 0x1F : 0x0F;
        for (int k = 1; k <= more; k++) c = c << 6 | (s[i + (size_t)k] & 0x3F);
        out[o++] = (uint8_t)c; out[o++] = (uint8_t)(c >> 8); i += (size_t)more + 1;
    }
    *len = o; return 1;
}

#ifdef __APPLE__
static size_t rd(void *ctx, uint64_t at, uint8_t *out, size_t n) {
    mach_vm_size_t got = 0;
    return mach_vm_read_overwrite(*(task_t *)ctx, at, n, (mach_vm_address_t)out, &got) == KERN_SUCCESS ? (size_t)got : 0;
}
static int path_of(int pid, char *out, size_t cap) { return proc_pidpath(pid, out, (uint32_t)cap) > 0; }
static unsigned long long search(int pid, uint8_t *buf) {
    task_t task; unsigned long long seen = 0;
    if (task_for_pid(mach_task_self(), pid, &task) != KERN_SUCCESS) { fputs("macOS does not let this read that program\n", stderr); exit(3); }
    task_suspend(task);
    for (mach_vm_address_t at = 0;;) {
        mach_vm_size_t n; vm_region_basic_info_data_64_t i; mach_msg_type_number_t c = VM_REGION_BASIC_INFO_COUNT_64; mach_port_t o;
        if (mach_vm_region(task, &at, &n, VM_REGION_BASIC_INFO_64, (vm_region_info_t)&i, &c, &o) != KERN_SUCCESS) break;
        if ((i.protection & (VM_PROT_READ | VM_PROT_WRITE)) == (VM_PROT_READ | VM_PROT_WRITE)) seen += region(rd, &task, at, at + n, buf);
        at += n;
    }
    task_resume(task);
    return seen;
}
#else
static size_t rd(void *ctx, uint64_t at, uint8_t *out, size_t n) { ssize_t g = pread(*(int *)ctx, out, n, (off_t)at); return g > 0 ? (size_t)g : 0; }
static int path_of(int pid, char *out, size_t cap) {
    char p[64]; snprintf(p, sizeof p, "/proc/%d/exe", pid);
    ssize_t n = readlink(p, out, cap - 1); if (n <= 0) return 0; out[n] = 0; return 1;
}
static unsigned long long search(int pid, uint8_t *buf) {
    char p[64], line[4096]; unsigned long long seen = 0;
    snprintf(p, sizeof p, "/proc/%d/mem", pid); int fd = open(p, O_RDONLY);
    snprintf(p, sizeof p, "/proc/%d/maps", pid); FILE *f = fopen(p, "r");
    if (fd < 0 || !f) { fputs("cannot read that program\n", stderr); exit(3); }
    while (fgets(line, sizeof line, f)) {
        unsigned long long a, b; char mode[8];
        if (sscanf(line, "%llx-%llx %7s", &a, &b, mode) == 3 && mode[0] == 'r' && mode[1] == 'w') seen += region(rd, &fd, a, b, buf);
    }
    return seen;
}
#endif

int main(int argc, char **argv) {
    char real[PATH_MAX * 4] = {0}, want[PATH_MAX], line[1024];
    if (argc != 3) { fputs("left <pid> <path of its program> < texts\n", stderr); return 2; }
    int pid = atoi(argv[1]);
    if (!realpath(argv[2], want) || !path_of(pid, real, sizeof real) || strcmp(real, want)) { fputs("that is not the program at this path\n", stderr); return 2; }
    if (!strncmp(real, "/Applications/", 14)) { fputs("an installed app is not looked at\n", stderr); return 2; }
    while (count < 32 && fgets(line, sizeof line, stdin)) {
        line[strcspn(line, "\r\n")] = 0;
        char *t = strchr(line, '\t'); if (!t) continue;
        *t++ = 0; Text *x = &texts[count]; size_t n = strlen(t);
        if (n < 6 || n > 255 || strlen(line) >= sizeof x->name) { fprintf(stderr, "%s: too short or too long\n", line); return 2; }
        strcpy(x->name, line); memcpy(x->b[0], t, n); x->n[0] = n;
        if (!utf16(x->b[0], n, x->b[1], &x->n[1])) { fprintf(stderr, "%s: a character this cannot turn into UTF-16\n", line); return 2; }
        count++;
    }
    uint8_t *buf = malloc(BLOCK + OVER);
    if (!count || !buf) { fputs("no texts\n", stderr); return 2; }
    unsigned long long seen = search(pid, buf);
    for (int t = 0; t < count; t++) printf("%s: %lu as UTF-8, %lu as UTF-16\n", texts[t].name, texts[t].found[0], texts[t].found[1]);
    printf("%llu MiB looked through\n", seen >> 20);
    return 0;
}
