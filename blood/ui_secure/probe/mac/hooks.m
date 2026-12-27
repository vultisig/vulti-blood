// For probe.sh: commands on standard input, one a line, when UISEC_HOOKS is set. Keys are put in
// this program's own event queue, so they take the way real ones take from there; nothing is
// sent to another program. UISEC_LIMIT ends the program after so many seconds in any case.
#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>
#include "vb_scan.h" // harness-kit/wipe, put beside this file by ../../workspace.sh

static uint8_t g_masked[64];
static size_t g_masked_len;
static int g_wide;
static NSWindow *g_other;

static void say(NSString *s) { printf("%s\n", s.UTF8String); fflush(stdout); }
static NSWindow *front(void) {
    for (NSWindow *w in NSApp.windows) if (w != g_other && w.isVisible && w.canBecomeKeyWindow) return w;
    return nil;
}

static void press(int code, NSEventModifierFlags f, NSString *chars) {
    for (int up = 0; up < 2; up++)
        [NSApp postEvent:[NSEvent keyEventWithType:up ? NSEventTypeKeyUp : NSEventTypeKeyDown location:NSZeroPoint modifierFlags:f
            timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:front().windowNumber context:nil characters:chars
            charactersIgnoringModifiers:chars isARepeat:NO keyCode:(unsigned short)code] atStart:NO];
}

// As programs type for a person: a system event with key code 0 and the text set by hand.
static void foreign(UniChar c) {
    for (int down = 1; down >= 0; down--) {
        CGEventRef e = CGEventCreateKeyboardEvent(NULL, 0, down);
        CGEventSetFlags(e, 0);
        CGEventKeyboardSetUnicodeString(e, 1, &c);
        NSEvent *n = [NSEvent eventWithCGEvent:e];
        // An event made here belongs to no window: the same one again, for the front window, with what AppKit reads in it.
        [NSApp postEvent:[NSEvent keyEventWithType:n.type location:NSZeroPoint modifierFlags:n.modifierFlags timestamp:n.timestamp
            windowNumber:front().windowNumber context:nil characters:n.characters charactersIgnoringModifiers:n.charactersIgnoringModifiers
            isARepeat:NO keyCode:n.keyCode] atStart:NO];
        CFRelease(e);
    }
}

// The key that types `c` on the layout in use.
static bool key_for(UniChar c, int *code, NSEventModifierFlags *f) {
    TISInputSourceRef src = TISCopyCurrentKeyboardLayoutInputSource();
    CFDataRef d = src ? TISGetInputSourceProperty(src, kTISPropertyUnicodeKeyLayoutData) : NULL;
    bool found = false;
    for (int shift = 0; d && shift < 2 && !found; shift++) {
        for (int k = 0; k < 64 && !found; k++) {
            UInt32 dead = 0; UniChar u[4]; UniCharCount n = 0;
            if (UCKeyTranslate((const UCKeyboardLayout *)(const void *)CFDataGetBytePtr(d), (UInt16)k, kUCKeyActionDown,
                    shift ? (shiftKey >> 8) & 0xFF : 0, LMGetKbdType(), kUCKeyTranslateNoDeadKeysMask, &dead, 4, &n, u) == noErr
                && n == 1 && u[0] == c) {
                *code = k, *f = shift ? NSEventModifierFlagShift : 0, found = true;
            }
        }
    }
    if (src) CFRelease(src);
    return found;
}
static void type(UniChar c) {
    int code; NSEventModifierFlags f;
    if (key_for(c, &code, &f)) press(code, f, [NSString stringWithCharacters:&c length:1]);
    else say(@"type: no key for a character on this layout");
}

// Every 8 letters in a row of the secret, as UTF-8 and as UTF-16.
static int pieces(const uint8_t *p, size_t n) {
    int found = 0;
    for (size_t i = 0; i + 16 <= n; i++) {
        if (!vb_first[p[i]]) continue;
        if (p[i + 1]) { found += vb_match_needles(p + i, n - i); continue; }
        for (size_t j = 0; j + 8 <= g_masked_len; j++) {
            size_t k = 0;
            while (k < 8 && !p[i + 2 * k + 1] && (uint8_t)(p[i + 2 * k] ^ VB_MASK) == g_masked[j + k]) k++;
            g_wide += k == 8;
        }
    }
    return found;
}

static void run(NSArray<NSString *> *a) {
    NSString *c = a[0], *arg = a.count > 1 ? a[1] : @"";
    if ([c isEqual:@"state"]) {
        say([NSString stringWithFormat:@"state: secure input %s, key window %s", IsSecureEventInputEnabled() ? "ON" : "off", front().isKeyWindow ? "yes" : "no"]);
    } else if ([c isEqual:@"type"]) {
        for (NSUInteger i = 0; i < arg.length; i++) type([arg characterAtIndex:i]);
    } else if ([c isEqual:@"secret"]) {
        for (size_t i = 0; i < g_masked_len; i++) type(g_masked[i] ^ VB_MASK);
    } else if ([c isEqual:@"foreign"]) {
        for (size_t i = 0; i < g_masked_len; i++) foreign(g_masked[i] ^ VB_MASK);
    } else if ([c isEqual:@"flood"]) { // From Name: 300 letters at once and a Tab, for the time until the Tab has worked.
        for (int i = 0; i < 300; i++) type('x');
        press(kVK_Tab, 0, @"\t");
        static dispatch_source_t t;
        NSTimeInterval from = NSProcessInfo.processInfo.systemUptime;
        t = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
        dispatch_source_set_timer(t, DISPATCH_TIME_NOW, NSEC_PER_MSEC, 0);
        dispatch_source_set_event_handler(t, ^{
            if (!IsSecureEventInputEnabled()) return;
            dispatch_source_cancel(t);
            say([NSString stringWithFormat:@"flood: 300 letters in %.0f ms", (NSProcessInfo.processInfo.systemUptime - from) * 1000]);
        });
        dispatch_resume(t);
    } else if ([c isEqual:@"burst"]) { // Tab, select all, and the secret, posted at once.
        press(kVK_Tab, 0, @"\t");
        int code; NSEventModifierFlags f;
        if (key_for('a', &code, &f)) press(code, f | NSEventModifierFlagCommand, @"a");
        for (size_t i = 0; i < g_masked_len; i++) type(g_masked[i] ^ VB_MASK);
    } else if ([c isEqual:@"tab"]) press(kVK_Tab, 0, @"\t");
    else if ([c isEqual:@"enter"]) press(kVK_Return, 0, @"\r");
    else if ([c isEqual:@"up"]) press(kVK_UpArrow, 0, @"\uF700");
    else if ([c isEqual:@"left"]) press(kVK_LeftArrow, 0, @"\uF702");
    else if ([c isEqual:@"delete"]) press(kVK_Delete, 0, @"\x7f");
    else if ([c isEqual:@"accent"]) { // Option+E, then E: é on the layouts that have it.
        press(kVK_ANSI_E, NSEventModifierFlagOption, @""), press(kVK_ANSI_E, 0, @"e");
    } else if ([c isEqual:@"cmd"]) {
        int code; NSEventModifierFlags f;
        if (key_for([arg characterAtIndex:0], &code, &f)) press(code, f | NSEventModifierFlagCommand, arg);
    } else if ([c isEqual:@"other"]) { // Another window of this program takes the keyboard.
        if (!g_other) {
            g_other = [[NSWindow alloc] initWithContentRect:NSMakeRect(80, 80, 200, 80) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
            g_other.releasedWhenClosed = NO, g_other.title = @"other";
        }
        [g_other makeKeyAndOrderFront:nil];
    } else if ([c isEqual:@"back"]) { [g_other orderOut:nil]; [front() makeKeyAndOrderFront:nil]; }
    else if ([c isEqual:@"mask"]) {
        g_masked_len = 0;
        for (NSUInteger i = 0; i + 1 < arg.length && g_masked_len < sizeof g_masked; i += 2)
            g_masked[g_masked_len++] = (uint8_t)strtoul([arg substringWithRange:NSMakeRange(i, 2)].UTF8String, NULL, 16);
        vb_needles_clear(), vb_needles_of_masked(g_masked, g_masked_len);
    } else if ([c isEqual:@"scan"]) {
        int heap, stack;
        g_wide = 0;
        vb_regions(pieces, &heap, &stack);
        say([NSString stringWithFormat:@"scan: UTF-8 %d, UTF-16 %d", heap + stack, g_wide]);
    } else say([@"unknown: " stringByAppendingString:c]);
}

void uisec_hooks(void);
void uisec_hooks(void) {
    const char *limit = getenv("UISEC_LIMIT");
    if (limit) alarm((unsigned)atoi(limit));
    if (!getenv("UISEC_HOOKS")) return;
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
