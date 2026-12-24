// Finding Blood's window, and the queue of what the native side has to say.
// Blood watches the pipe (`Shell.fd`), so a native event wakes its loop.
#import "up.h"
#include <fcntl.h>
#include <stdatomic.h>
#include <unistd.h>

static UpEvent g_queue[256];
static uint32_t g_head, g_tail; // main thread only
static int g_pipe[2] = { -1, -1 };

int32_t up_start(void) {
    if (g_pipe[0] >= 0) return g_pipe[0];
    if (pipe(g_pipe)) return -1;
    for (int i = 0; i < 2; i++) fcntl(g_pipe[i], F_SETFL, O_NONBLOCK), fcntl(g_pipe[i], F_SETFD, FD_CLOEXEC);
    return g_pipe[0];
}

void up_push(UpEvent e) {
    if (g_tail - g_head == 256) return;
    g_queue[g_tail++ % 256] = e;
    (void)write(g_pipe[1], "", 1);
}

int32_t up_next(UpEvent *out) {
    if (g_head == g_tail) {
        char b[64];
        while (read(g_pipe[0], b, sizeof b) > 0) {}
        return 0;
    }
    *out = g_queue[g_head++ % 256];
    return 1;
}

NSWindow *up_window(uint64_t host) { return (__bridge NSWindow *)blood_mac_nswindow(host); }

NSView *up_canvas(NSWindow *w) {
    for (NSView *v in w.contentView.subviews)
        if ([NSStringFromClass(v.class) isEqualToString:@"UiMetalView"]) return v;
    return nil;
}

NSString *up_text(const uint8_t *p, size_t n) {
    return [[NSString alloc] initWithBytes:p length:n encoding:NSUTF8StringEncoding] ?: @"";
}

// Light or dark, as the system has it: `ui` fixes each window's appearance
// from the theme it is given, so the app's own is asked.
@interface UpLook : NSObject
@end
@implementation UpLook
- (void)observeValueForKeyPath:(NSString *)k ofObject:(id)o change:(NSDictionary *)c context:(void *)x {
    (void)k, (void)o, (void)c, (void)x;
    up_push((UpEvent){ .kind = UP_LOOK });
}
@end

int32_t up_dark(void) {
    static UpLook *look;
    if (!look) {
        look = [UpLook new];
        [NSApplication.sharedApplication addObserver:look forKeyPath:@"effectiveAppearance" options:0 context:NULL];
    }
    NSAppearanceName n = [NSApp.effectiveAppearance bestMatchFromAppearancesWithNames:@[ NSAppearanceNameAqua, NSAppearanceNameDarkAqua ]];
    return [n isEqualToString:NSAppearanceNameDarkAqua];
}

// When the wall clock's next second begins, on the clock `ui`'s timers use.
uint64_t up_next_second(void) {
    extern uint64_t blood_ui_now_ns(void);
    struct timespec t;
    clock_gettime(CLOCK_REALTIME, &t);
    return blood_ui_now_ns() + (1000000000ull - (uint64_t)t.tv_nsec) + 1000000ull;
}
