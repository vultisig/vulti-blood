/* For wipe.rs: makes passwords with the library argv[1], wipes its own
 * buffers, and counts the places in memory that still hold eight bytes of one.
 * argv[2]: "control", one copy left on purpose; "supplied" and "system", the
 * two ways of making one; "small", no room for it. A third argument is the
 * number of words. Prints the result, the places off the stack and on it.
 *
 * A password is words, and the memory of any process holds words run
 * together ("...ErrorDomain..."), which eight bytes of a password now and then
 * match. So the program forks before the first password: a place counts only
 * when the parent, which never makes one, does not hold the same bytes there. */
#define __STDC_WANT_LIB_EXT1__ 1
#include "vb_scan.h"
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

typedef int32_t (*supplied_fn)(uint64_t, uint64_t, uint64_t, const uint8_t *, size_t, uint8_t *, size_t);
typedef int32_t (*system_fn)(uint64_t, uint64_t, uint64_t, uint8_t *, size_t);

static uint8_t out[256], random_bytes[256], kept[256];

/* A place that holds eight bytes of a password, and those bytes, masked. */
struct hit {
    const uint8_t *at;
    uint8_t masked[VB_WINDOW];
};
static struct hit hits[1024];
static int nhits;

static int places(const uint8_t *p, size_t n) {
    int found = 0;
    for (size_t i = 0; i < n; i++) {
        if (!vb_match_needles(p + i, n - i)) continue;
        found++;
        if (nhits < (int)(sizeof hits / sizeof *hits)) {
            hits[nhits].at = p + i;
            for (int k = 0; k < VB_WINDOW; k++) hits[nhits].masked[k] = p[i + k] ^ VB_MASK;
            nhits++;
        }
    }
    return found;
}

static int on_stack(const uint8_t *p) {
    const uint8_t *top = pthread_get_stackaddr_np(pthread_self());
    return p < top && p >= top - pthread_get_stacksize_np(pthread_self());
}

/* The parent's side: how many of the places told of did not hold those bytes
 * before there was a password. -1 when the child did not finish. */
static int new_places(int from, pid_t child) {
    struct hit h;
    int found = 0, status = 1;
    while (read(from, &h, sizeof h) == sizeof h) {
        uint8_t was[VB_WINDOW];
        mach_vm_size_t got = 0;
        int same = !mach_vm_read_overwrite(mach_task_self(), (mach_vm_address_t)h.at, VB_WINDOW, (mach_vm_address_t)was, &got);
        for (int k = 0; same && k < VB_WINDOW; k++) same = (uint8_t)(was[k] ^ VB_MASK) == h.masked[k];
        found += !same;
    }
    return waitpid(child, &status, 0) == child && status == 0 ? found : -1;
}

int main(int argc, char **argv) {
    void *lib = argc == 4 ? dlopen(argv[1], RTLD_NOW) : NULL;
    if (!lib) return 1;
    supplied_fn supplied = (supplied_fn)dlsym(lib, "vb_genpass_generate_password");
    system_fn system_ = (system_fn)dlsym(lib, "vb_genpass_generate_password_system");
    if (!supplied || !system_) return 2;
    char c = argv[2][0] == 's' ? argv[2][1] : argv[2][0]; /* c, u, y, m */
    uint64_t words = strtoull(argv[3], NULL, 10);
    int32_t r = 0;
    int to[2];
    if (pipe(to)) return 4;
    pid_t child = fork();
    if (child < 0) return 4;
    if (child) {
        close(to[1]);
        /* The child's first line: the result and the places on its stack. */
        int32_t said[2];
        if (read(to[0], said, sizeof said) != sizeof said) return 5;
        int found = new_places(to[0], child);
        if (found < 0) return 6;
        printf("%d %d %d\n", said[0], found, said[1]);
        return 0;
    }
    close(to[0]);
    for (int i = 0; i < 8; i++) {
        arc4random_buf(random_bytes, sizeof random_bytes);
        const uint8_t *password = out;
        size_t n;
        if (c == 'y') {
            r = system_(words, 1, 1, out, sizeof out);
            n = r > 0 ? r : 0;
        } else {
            r = supplied(words, 1, 1, random_bytes, sizeof random_bytes, out, sizeof out);
            password = out + 4, n = r > 4 ? r - 4 : 0;
        }
        if (n < VB_WINDOW) return 3;
        vb_needles_of(password, n);
        if (c == 'c' && i == 7) memcpy(kept, password, n);
        memset_s(out, sizeof out, 0, sizeof out);
        if (c == 'm') {
            /* The same password again, made and then not given out. */
            r = supplied(words, 1, 1, random_bytes, sizeof random_bytes, out, 6);
            memset_s(out, sizeof out, 0, sizeof out);
        }
        memset_s(random_bytes, sizeof random_bytes, 0, sizeof random_bytes);
    }
    int heap, stack;
    vb_regions(places, &heap, &stack);
    if (heap + stack > nhits) return 7;
    int32_t said[2] = {r, stack};
    if (write(to[1], said, sizeof said) != sizeof said) return 8;
    for (int i = 0; i < nhits; i++)
        if (!on_stack(hits[i].at) && write(to[1], &hits[i], sizeof hits[i]) != sizeof hits[i]) return 8;
}
