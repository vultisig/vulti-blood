// For the tests only: commands on standard input, one a line, when UP_HOOKS
// is set. Everything happens inside this process: nothing is sent to the
// screen or to another program. UP_LIMIT is a number of seconds after which
// the program ends itself, whatever became of the script that started it.
#import "up.h"
#import <QuartzCore/QuartzCore.h>
#include <mach/mach.h>
#include <sys/resource.h>
#include <sys/sysctl.h>

extern uint64_t blood_ui_post_event(uint64_t host, uint64_t kind, uint64_t mods, int64_t a, int64_t b);

static uint64_t g_host, g_seen;
static int g_pick = -1, g_frames;
static NSString *g_shot;

// What is being timed: the time from an input to the end of the turn that
// drew its frame, over and over.
static int g_left;
static void (^g_step)(int);
static double g_t0, g_times[512];
static int g_n;

static void say(NSString *s) { printf("%s\n", s.UTF8String); fflush(stdout); }
static NSWindow *front(void) { return up_window(g_host); }
static double cpu(void) {
    struct rusage u;
    getrusage(RUSAGE_SELF, &u);
    return u.ru_utime.tv_sec + u.ru_stime.tv_sec + (u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6;
}
static double age(void) { // since the process was started
    struct kinfo_proc k;
    size_t n = sizeof k;
    int mib[] = { CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid() };
    if (sysctl(mib, 4, &k, &n, NULL, 0)) return 0;
    struct timeval now;
    gettimeofday(&now, NULL);
    return (now.tv_sec - k.kp_proc.p_starttime.tv_sec) + (now.tv_usec - k.kp_proc.p_starttime.tv_usec) / 1e6;
}

static NSEvent *mouse(NSEventType t, double x, double y, NSEventModifierFlags f) {
    NSView *c = up_canvas(front());
    return [NSEvent mouseEventWithType:t location:[c convertPoint:NSMakePoint(x, y) toView:nil] modifierFlags:f
                             timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:front().windowNumber
                               context:nil eventNumber:0 clickCount:1 pressure:1];
}
// Keys go into Blood's own inbox, as its host puts them there: AppKit gives
// keys to the key window only, and whoever uses this Mac may be typing elsewhere.
enum { HK_ENTER = 13, HK_ESCAPE = 27, HK_TAB = 9, HK_BACK = 127, HK_UP = 0xF700, HK_DOWN = 0xF701 };
static void key(int code, int mods) { blood_ui_post_event(g_host, 7, (uint64_t)mods, code, 0); }
static void typed(NSString *s) { [(id<NSTextInputClient>)up_canvas(front()) insertText:s replacementRange:NSMakeRange(NSNotFound, 0)]; }
static void wheel(double x, double y, double dy) {
    blood_ui_post_event(g_host, 3, 0, (int64_t)(x * 16), (int64_t)(y * 16));
    blood_ui_post_event(g_host, 6, 0, 0, (int64_t)(-dy * 16));
}

static int by_size(const void *a, const void *b) { double x = *(double *)a, y = *(double *)b; return (x > y) - (x < y); }
static void time_it(NSString *what, int times, void (^step)(int)) {
    g_left = times, g_n = 0, g_step = step;
    g_t0 = CACurrentMediaTime();
    step(0);
    static NSString *name;
    name = what;
    // Reports when all are done, or says how many never drew.
    __block int waits = 0;
    [NSTimer scheduledTimerWithTimeInterval:0.25 repeats:YES block:^(NSTimer *t) {
        if (g_left && ++waits < 40) return;
        [t invalidate];
        g_step = nil;
        if (!g_n) { say([name stringByAppendingString:@": nothing was drawn"]); return; }
        double sum = 0;
        for (int i = 0; i < g_n; i++) sum += g_times[i];
        qsort(g_times, (size_t)g_n, sizeof *g_times, by_size);
        say([NSString stringWithFormat:@"%@: %d timed, median %.1f ms, mean %.1f, worst %.1f%@", name, g_n, g_times[g_n / 2] * 1e3, sum / g_n * 1e3,
             g_times[g_n - 1] * 1e3, g_left ? [NSString stringWithFormat:@", %d not drawn", g_left] : @""]);
    }];
}

// After each turn: how many frames Blood has encoded, and a number that is
// another when the list shows something else.
void up_turn(uint64_t encoded, uint64_t stamp, uint32_t open) {
    static uint64_t shown;
    static BOOL once;
    double now = CACurrentMediaTime();
    if (encoded == g_seen) return;
    g_seen = encoded;
    g_frames++;
    BOOL other = stamp != shown;
    shown = stamp;
    if (!once) once = YES, say([NSString stringWithFormat:@"first frame %.0f ms after the process began", age() * 1e3]);
    static uint32_t was;
    if (open && !was && getenv("UP_HOOKS")) say([NSString stringWithFormat:@"list drawn %.0f ms after Return", (now - g_t0) * 1e3]);
    was = open;
    if (!other || !g_step || !g_left) return;
    g_times[g_n++] = now - g_t0;
    if (--g_left == 0 || g_n == 512) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        if (!g_step) return;
        g_t0 = CACurrentMediaTime();
        g_step(g_n);
    });
}

int64_t up_shot_path(uint8_t *out, size_t cap) {
    NSData *d = [g_shot dataUsingEncoding:NSUTF8StringEncoding];
    if (!d || d.length > cap) return 0;
    memcpy(out, d.bytes, d.length);
    return (int64_t)d.length;
}

static NSString *text_of(id e, SEL s) {
    id v = [e respondsToSelector:s] ? ((id (*)(id, SEL))[e methodForSelector:s])(e, s) : nil;
    return [v isKindOfClass:NSString.class] ? v : v ? [v description] : @"";
}
// What a screen reader is given: role, title, label, value, state.
static void tree(NSArray *kids, int depth) {
    for (id e in kids) {
        NSRect r = [e accessibilityFrame];
        NSMutableString *s = [NSMutableString stringWithFormat:@"%*s%@", depth * 2, "", [e accessibilityRole]];
        for (NSString *k in @[ @"Title", @"Label", @"Value" ]) {
            NSString *t = text_of(e, NSSelectorFromString([@"accessibility" stringByAppendingString:k]));
            if (t.length) [s appendFormat:@" %@=\"%@\"", k.lowercaseString, t];
        }
        if ([e respondsToSelector:@selector(isAccessibilitySelected)] && [e isAccessibilitySelected]) [s appendString:@" SELECTED"];
        if ([e respondsToSelector:@selector(isAccessibilityFocused)] && [e isAccessibilityFocused]) [s appendString:@" FOCUSED"];
        say([s stringByAppendingFormat:@" %.0fx%.0f", r.size.width, r.size.height]);
        tree([e accessibilityChildren], depth + 1);
    }
}
// The first with this name (or a name that begins with it and a space).
static id named(NSArray *kids, NSString *name) {
    for (id e in kids) {
        for (NSString *k in @[ @"accessibilityTitle", @"accessibilityLabel" ]) {
            NSString *t = text_of(e, NSSelectorFromString(k));
            if ([t isEqual:name] || [t hasPrefix:[name stringByAppendingString:@" "]]) return e;
        }
        id in = named([e accessibilityChildren], name);
        if (in) return in;
    }
    return nil;
}
static BOOL press_menu(NSMenu *m, NSString *name) {
    for (NSMenuItem *i in m.itemArray) {
        if (i.submenu && press_menu(i.submenu, name)) return YES;
        if (!i.submenu && [i.title isEqual:name]) return [m performActionForItemAtIndex:[m indexOfItem:i]], YES;
    }
    return NO;
}

static void run(NSArray<NSString *> *a) {
    NSString *c = a[0], *rest = a.count > 1 ? [[a subarrayWithRange:NSMakeRange(1, a.count - 1)] componentsJoinedByString:@" "] : @"";
    double x = a.count > 1 ? a[1].doubleValue : 0, y = a.count > 2 ? a[2].doubleValue : 0;
    if ([c isEqual:@"unlock"]) { // a made-up passphrase, then Return
        up_field(1).stringValue = rest;
        g_t0 = CACurrentMediaTime();
        up_push((UpEvent){ .host = g_host, .kind = UP_SUBMIT, .id = 1 });
    } else if ([c isEqual:@"right"]) [NSApp postEvent:mouse(NSEventTypeRightMouseDown, x, y, 0) atStart:NO], [NSApp postEvent:mouse(NSEventTypeRightMouseUp, x, y, 0) atStart:NO];
    else if ([c isEqual:@"click"]) [NSApp postEvent:mouse(NSEventTypeLeftMouseDown, x, y, 0) atStart:NO], [NSApp postEvent:mouse(NSEventTypeLeftMouseUp, x, y, 0) atStart:NO];
    else if ([c isEqual:@"tab"]) key(HK_TAB, 0);
    else if ([c isEqual:@"return"]) key(HK_ENTER, 0);
    else if ([c isEqual:@"escape"]) key(HK_ESCAPE, 0);
    else if ([c isEqual:@"key-back"]) key(HK_BACK, 0);
    else if ([c isEqual:@"up"]) key(HK_UP, 0);
    else if ([c isEqual:@"down"]) key(HK_DOWN, 0);
    else if ([c isEqual:@"cmd"]) { // the menu bar first, then the window, as the host has it
        NSEvent *e = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:NSEventModifierFlagCommand
                                     timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:front().windowNumber context:nil
                                    characters:a[1] charactersIgnoringModifiers:a[1] isARepeat:NO keyCode:0];
        BOOL menu = [NSApp.mainMenu performKeyEquivalent:e];
        say([NSString stringWithFormat:@"cmd+%@: %s", a[1], menu ? "the menu bar's" : "the window's"]);
        if (!menu) key([a[1] characterAtIndex:0], 1);
    }
    else if ([c isEqual:@"type"]) for (NSUInteger i = 0; i < rest.length; i++) typed([rest substringWithRange:NSMakeRange(i, 1)]);
    else if ([c isEqual:@"wheel"]) wheel(x, y, a[3].doubleValue);
    else if ([c isEqual:@"size"]) [front() setContentSize:NSMakeSize(x, y)];
    else if ([c isEqual:@"look"]) NSApp.appearance = [NSAppearance appearanceNamed:[rest isEqual:@"dark"] ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua];
    else if ([c isEqual:@"pick"]) g_pick = (int)x;
    else if ([c isEqual:@"shot"]) g_shot = rest, up_push((UpEvent){ .kind = UP_SHOT });
    else if ([c isEqual:@"press"]) {
        id e = named(up_canvas(front()).accessibilityChildren, rest);
        say([NSString stringWithFormat:@"press %@: %s", rest, !e ? "NOT FOUND" : [e accessibilityPerformPress] ? "ok" : "refused"]);
    } else if ([c isEqual:@"menu"]) say([NSString stringWithFormat:@"menu %@: %s", rest, press_menu(NSApp.mainMenu, rest) ? "ok" : "NOT FOUND"]);
    else if ([c isEqual:@"see"]) say([NSString stringWithFormat:@"window %s, %s, scale %.0f, in front of others: %s", front().isKeyWindow ? "key" : "not key",
                                         front().occlusionState & NSWindowOcclusionStateVisible ? "visible" : "NOT VISIBLE", front().backingScaleFactor, NSApp.isActive ? "yes" : "no"]);
    else if ([c isEqual:@"tree"]) for (NSWindow *w in NSApp.windows) { if (up_canvas(w)) say([@"window " stringByAppendingString:w.title]), tree(up_canvas(w).accessibilityChildren, 1); }
    else if ([c isEqual:@"menubar"]) {
        for (NSMenuItem *i in NSApp.mainMenu.itemArray) say([NSString stringWithFormat:@"  menu %@: %@", i.submenu.title, [[i.submenu.itemArray valueForKey:@"title"] componentsJoinedByString:@", "]]);
    } else if ([c isEqual:@"board"]) {
        NSPasteboard *b = [NSPasteboard pasteboardWithName:@"vulti-proto"];
        say([NSString stringWithFormat:@"private pasteboard: %lu characters, types %@", (unsigned long)[b stringForType:NSPasteboardTypeString].length, [b.types componentsJoinedByString:@" "]]);
    } else if ([c isEqual:@"mem"]) {
        task_vm_info_data_t i;
        mach_msg_type_number_t n = TASK_VM_INFO_COUNT;
        task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&i, &n);
        say([NSString stringWithFormat:@"footprint %.1f MB", i.phys_footprint / 1048576.0]);
    } else if ([c isEqual:@"idle"]) { // seconds
        double c0 = cpu(), t0 = CACurrentMediaTime();
        int f0 = g_frames;
        [NSTimer scheduledTimerWithTimeInterval:x repeats:NO block:^(NSTimer *t) {
            (void)t;
            say([NSString stringWithFormat:@"idle: %.2f%% of a core over %.1f s, %d frames", (cpu() - c0) / (CACurrentMediaTime() - t0) * 100,
                 CACurrentMediaTime() - t0, g_frames - f0]);
        }];
    } else if ([c isEqual:@"search-time"]) {
        // b a n k, then the four taken away again: each a key press in the field.
        time_it(@"key to list redrawn", 50, ^(int i) { i % 8 < 4 ? typed([@"bank" substringWithRange:NSMakeRange((NSUInteger)i % 8, 1)]) : key(HK_BACK, 0); });
    } else if ([c isEqual:@"scroll-time"]) time_it(@"wheel to list redrawn", 100, ^(int i) { (void)i; wheel(500, 400, 130); });
    else say([@"unknown: " stringByAppendingString:c]);
}

// `ui` brings its window to the front. A test gives the front back at once to
// the program that had it, and works behind it.
static NSRunningApplication *g_before;
__attribute__((constructor)) static void before(void) {
    if (getenv("UP_HOOKS")) @autoreleasepool { g_before = NSWorkspace.sharedWorkspace.frontmostApplication; }
}

int32_t up_asked(const uint8_t *name, size_t n) { return getenv(up_text(name, n).UTF8String) != NULL; }

void up_hooks(uint64_t main) {
    g_host = main;
    const char *limit = getenv("UP_LIMIT");
    if (limit) alarm((unsigned)atoi(limit));
    if (!getenv("UP_HOOKS")) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 200 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ if (g_before) [NSApp yieldActivationToApplication:g_before], [g_before activateFromApplication:NSRunningApplication.currentApplication options:0]; });
    [NSNotificationCenter.defaultCenter addObserverForName:NSMenuDidBeginTrackingNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
        NSMenu *m = n.object;
        say([NSString stringWithFormat:@"context menu open: %@", [[m.itemArray valueForKey:@"title"] componentsJoinedByString:@", "]]);
        int pick = g_pick;
        [NSRunLoop.mainRunLoop addTimer:[NSTimer timerWithTimeInterval:0.4 repeats:NO block:^(NSTimer *t) {
            (void)t;
            [m cancelTracking];
            if (pick >= 0) [m performActionForItemAtIndex:pick];
        }] forMode:NSRunLoopCommonModes];
    }];
    static dispatch_source_t in;
    static NSMutableData *part;
    part = [NSMutableData new];
    in = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_event_handler(in, ^{
        char b[512];
        ssize_t n = read(0, b, sizeof b);
        if (n <= 0) { dispatch_source_cancel(in); return; }
        for (ssize_t i = 0; i < n; i++) {
            if (b[i] != '\n') { [part appendBytes:b + i length:1]; continue; }
            NSString *line = [[NSString alloc] initWithData:part encoding:NSUTF8StringEncoding];
            part.length = 0;
            if (line.length) run([line componentsSeparatedByString:@" "]);
        }
    });
    dispatch_resume(in);
}
