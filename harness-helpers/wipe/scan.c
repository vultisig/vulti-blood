/* Loaded into a helper of this harness (DYLD_INSERT_LIBRARIES, the helpers being
 * signed ad hoc; LD_PRELOAD on Linux) to look through all the memory it can write, when asked: the
 * harness puts the secret, masked, in VB_SCAN_DIR/needles and then makes
 * VB_SCAN_DIR/go; the count of places that hold eight bytes in a row of it goes
 * to VB_SCAN_DIR/found. The main thread's stack is looked through too. */
#include "vb_scan.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static char needles[1024], go[1024], found[1024], tmp[1024];
static uint8_t masked[512];

static void *scan(void *x) {
    for (;; usleep(2000)) {
        if (access(go, F_OK)) continue;
        FILE *f = fopen(needles, "r");
        size_t n = f ? fread(masked, 1, sizeof masked, f) : 0;
        if (f) fclose(f);
        vb_needles_clear();
        vb_needles_of_masked(masked, n);
        int off, on;
        vb_scan(vb_match_needles, &off, &on);
        f = fopen(tmp, "w");
        fprintf(f, "%d %d\n", off + on, vb_needles);
        fclose(f);
        unlink(go);
        rename(tmp, found);
    }
    return x;
}

__attribute__((constructor)) static void start(void) {
    const char *d = getenv("VB_SCAN_DIR");
    if (!d) return;
    snprintf(needles, sizeof needles, "%s/needles", d);
    snprintf(go, sizeof go, "%s/go", d);
    snprintf(found, sizeof found, "%s/found", d);
    snprintf(tmp, sizeof tmp, "%s/found.new", d);
    pthread_t t;
    pthread_create(&t, 0, scan, 0);
}
