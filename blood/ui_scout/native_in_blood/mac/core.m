// Finding Blood's window, and the queue of what the native side has to say.
// Blood watches the pipe (`Shell.fd`), so a native event wakes its loop.
#import "nib.h"
#include <fcntl.h>
#include <stdatomic.h>
#include <unistd.h>

static NibEvent g_queue[256];
static uint32_t g_head, g_tail; // main thread only
static int g_pipe[2] = { -1, -1 };

int32_t nib_start(void) {
    if (g_pipe[0] >= 0) return g_pipe[0];
    if (pipe(g_pipe)) return -1;
    for (int i = 0; i < 2; i++) fcntl(g_pipe[i], F_SETFL, O_NONBLOCK), fcntl(g_pipe[i], F_SETFD, FD_CLOEXEC);
    return g_pipe[0];
}

void nib_push(NibEvent e) {
    if (g_tail - g_head == 256) return;
    g_queue[g_tail++ % 256] = e;
    (void)write(g_pipe[1], "", 1);
}

int32_t nib_next(NibEvent *out) {
    if (g_head == g_tail) {
        char b[64];
        while (read(g_pipe[0], b, sizeof b) > 0) {}
        return 0;
    }
    *out = g_queue[g_head++ % 256];
    return 1;
}

NSWindow *nib_window(uint64_t host) { return (__bridge NSWindow *)blood_mac_nswindow(host); }

NSView *nib_canvas(NSWindow *w) {
    for (NSView *v in w.contentView.subviews)
        if ([NSStringFromClass(v.class) isEqualToString:@"UiMetalView"]) return v;
    return nil;
}

NSString *nib_text(const uint8_t *p, size_t n) {
    return [[NSString alloc] initWithBytes:p length:n encoding:NSUTF8StringEncoding] ?: @"";
}
