// For the tests only: commands on standard input, one a line, when NIB_HOOKS
// is set. Everything happens inside this process: nothing is sent to the
// screen or to another program. NIB_LIMIT is a number of seconds after which
// the program ends itself, whatever became of the script that started it.
#import "nib.h"
#include "../../../../harness-kit/wipe/vb_scan.h"
#include <Carbon/Carbon.h>
#import <QuartzCore/QuartzCore.h>

extern uint64_t blood_ui_post_event(uint64_t host, uint64_t kind, uint64_t mods, int64_t a, int64_t b);

static uint64_t g_host[2];
static int g_pick = -1, g_turns, g_apart;
static double g_worst, g_since, g_longest;

static void say(NSString *s) { printf("%s\n", s.UTF8String); fflush(stdout); }
static NSWindow *front(void) { return nib_window(g_host[0]); }

static NSEvent *mouse(NSEventType t, double x, double y, NSEventModifierFlags f) {
    NSView *c = nib_canvas(front());
    return [NSEvent mouseEventWithType:t location:[c convertPoint:NSMakePoint(x, y) toView:nil] modifierFlags:f
                             timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:front().windowNumber
                               context:nil eventNumber:0 clickCount:1 pressure:1];
}
static void key(NSString *s, int code, NSEventModifierFlags f) {
    for (int up = 0; up < 2; up++)
        [NSApp postEvent:[NSEvent keyEventWithType:up ? NSEventTypeKeyUp : NSEventTypeKeyDown location:NSZeroPoint modifierFlags:f
                                         timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:front().windowNumber context:nil
                                        characters:s charactersIgnoringModifiers:s isARepeat:NO keyCode:(unsigned short)code] atStart:NO];
}

// Blood's accessibility elements for `View.surface`: role 11, "embed".
static void embeds(NSArray *kids, NSMutableArray *out) {
    for (id e in kids) {
        if ([e respondsToSelector:NSSelectorFromString(@"roleRaw")] && [[e valueForKey:@"roleRaw"] intValue] == 11) [out addObject:e];
        embeds([e accessibilityChildren], out);
    }
}
// How far a field is from where Blood last drew its place.
static double apart(uint32_t slot, NSUInteger nth) {
    NSMutableArray *a = [NSMutableArray new];
    embeds(nib_canvas(front()).accessibilityChildren, a);
    NSView *f = nib_field(slot);
    if (a.count <= nth || !f || f.superview.hidden) return 0;
    NSRect want = [a[nth] accessibilityFrame], is = [f.window convertRectToScreen:[f convertRect:f.bounds toView:nil]];
    return NSIsEmptyRect(want) ? 0 : fabs(NSMidY(want) - NSMidY(is));
}

static void state(void) {
    NSWindow *w = front();
    id r = w.firstResponder;
    NSText *ed = [r isKindOfClass:NSText.class] ? r : nil;
    say([NSString stringWithFormat:@"state: responder %@%@, secure input %s, key window %d, scale %.0f", NSStringFromClass([r class]),
         ed.delegate ? [NSString stringWithFormat:@" of %@", NSStringFromClass([(id)ed.delegate class])] : @"",
         IsSecureEventInputEnabled() ? "ON" : "off", w.isKeyWindow, w.backingScaleFactor]);
    for (NSView *v in w.contentView.subviews)
        say([NSString stringWithFormat:@"  view %@ %@%s%s", NSStringFromClass(v.class), NSStringFromRect(v.frame), v.hidden ? " hidden" : "",
             v.subviews.count && [v.subviews[0] isKindOfClass:NSSecureTextField.class] ? " (holds a secure field)" : ""]);
}

// Every 8 letters in a row of the secret, as UTF-8 and as UTF-16.
static uint8_t g_mask8[64];
static size_t g_mn;
static int g_wide;
static int pieces(const uint8_t *p, size_t n) {
    int found = 0;
    for (size_t i = 0; i + 16 <= n; i++) {
        if (!vb_first[p[i]]) continue;
        if (!p[i + 1]) {
            for (size_t j = 0; j + 8 <= g_mn; j++) {
                size_t k = 0;
                while (k < 8 && !p[i + 2 * k + 1] && (uint8_t)(p[i + 2 * k] ^ VB_MASK) == g_mask8[j + k]) k++;
                g_wide += k == 8;
            }
        } else found += vb_match_needles(p + i, n - i);
    }
    return found;
}

static void run(NSArray<NSString *> *a) {
    NSString *c = a[0];
    double x = a.count > 1 ? a[1].doubleValue : 0, y = a.count > 2 ? a[2].doubleValue : 0;
    if ([c isEqual:@"state"]) state();
    else if ([c isEqual:@"right"]) [NSApp postEvent:mouse(NSEventTypeRightMouseDown, x, y, 0) atStart:NO], [NSApp postEvent:mouse(NSEventTypeRightMouseUp, x, y, 0) atStart:NO];
    else if ([c isEqual:@"control"]) [NSApp postEvent:mouse(NSEventTypeLeftMouseDown, x, y, NSEventModifierFlagControl) atStart:NO], [NSApp postEvent:mouse(NSEventTypeLeftMouseUp, x, y, 0) atStart:NO];
    else if ([c isEqual:@"click"]) [NSApp postEvent:mouse(NSEventTypeLeftMouseDown, x, y, 0) atStart:NO], [NSApp postEvent:mouse(NSEventTypeLeftMouseUp, x, y, 0) atStart:NO];
    else if ([c isEqual:@"tab"]) key(@"\t", 48, 0);
    else if ([c isEqual:@"backtab"]) key(@"\x19", 48, NSEventModifierFlagShift);
    else if ([c isEqual:@"return"]) key(@"\r", 36, 0);
    else if ([c isEqual:@"escape"]) key(@"\x1b", 53, 0);
    else if ([c isEqual:@"cmd"]) key(a[1], [a[1] isEqual:@"n"] ? 45 : 37, NSEventModifierFlagCommand);
    else if ([c isEqual:@"type"]) for (NSUInteger i = 0; i < a[1].length; i++) key([a[1] substringWithRange:NSMakeRange(i, 1)], 0, 0);
    else if ([c isEqual:@"secret"]) for (size_t i = 0; i < g_mn; i++) key([NSString stringWithFormat:@"%c", g_mask8[i] ^ VB_MASK], 0, 0);
    else if ([c isEqual:@"wheel"]) {
        blood_ui_post_event(g_host[0], 3, 0, (int64_t)(x * 16), (int64_t)(y * 16));
        blood_ui_post_event(g_host[0], 6, 0, 0, (int64_t)(-a[3].doubleValue * 16));
    } else if ([c isEqual:@"size"]) [front() setContentSize:NSMakeSize(x, y)];
    else if ([c isEqual:@"pick"]) g_pick = (int)x;
    else if ([c isEqual:@"lag"]) say([NSString stringWithFormat:@"lag: %d of %d turns ended with a field out of place, worst %.1f points, longest %.0f ms", g_apart, g_turns, g_worst, g_longest * 1000]), g_turns = g_apart = 0, g_worst = g_longest = 0;
    else if ([c isEqual:@"menubar"]) {
        for (NSMenuItem *i in NSApp.mainMenu.itemArray) say([NSString stringWithFormat:@"  menu %@: %@", i.submenu.title, [[i.submenu.itemArray valueForKey:@"title"] componentsJoinedByString:@", "]]);
    } else if ([c isEqual:@"board"]) {
        NSPasteboard *b = [NSPasteboard pasteboardWithName:@"nib-probe"];
        say([NSString stringWithFormat:@"private pasteboard: %lu characters, types %@", (unsigned long)[b stringForType:NSPasteboardTypeString].length, [b.types componentsJoinedByString:@" "]]);
    } else if ([c isEqual:@"mask"]) {
        g_mn = 0;
        for (NSUInteger i = 0; i + 1 < a[1].length; i += 2) g_mask8[g_mn++] = (uint8_t)strtoul([a[1] substringWithRange:NSMakeRange(i, 2)].UTF8String, NULL, 16);
        vb_needles_clear(), vb_needles_of_masked(g_mask8, g_mn);
    } else if ([c isEqual:@"scan"]) {
        int heap, stack;
        double t0 = CACurrentMediaTime();
        g_wide = 0;
        vb_regions(pieces, &heap, &stack);
        say([NSString stringWithFormat:@"scan: pieces of the secret in memory: UTF-8 %d, UTF-16 %d (%.1f s)", heap + stack, g_wide, CACurrentMediaTime() - t0]);
    } else say([@"unknown: " stringByAppendingString:c]);
}

int32_t nib_asked(const uint8_t *name, size_t n) { return getenv(nib_text(name, n).UTF8String) != NULL; }

void nib_hooks(uint64_t main, uint64_t second) {
    g_host[0] = main, g_host[1] = second;
    static BOOL once;
    if (once) return;
    once = YES;
    const char *limit = getenv("NIB_LIMIT");
    if (limit) alarm((unsigned)atoi(limit));
    if (!getenv("NIB_HOOKS")) return;
    // Last thing before Core Animation shows what changed (its observer is at 2000000).
    CFRunLoopAddObserver(CFRunLoopGetMain(), CFRunLoopObserverCreateWithHandler(NULL, kCFRunLoopBeforeWaiting | kCFRunLoopExit, true, 1999000, ^(CFRunLoopObserverRef o, CFRunLoopActivity act) {
        (void)o, (void)act;
        double d = apart(2, 1);
        double now = CACurrentMediaTime();
        g_turns++, g_apart += d > 0.6, g_worst = MAX(g_worst, d);
        if (d <= 0.6) g_since = 0;
        else if (!g_since) g_since = now;
        if (g_since) g_longest = MAX(g_longest, now - g_since);
    }), kCFRunLoopCommonModes);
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
