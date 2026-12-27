// Keys are put in this program's own event queue, as the secure probe's `flood` does. TYPEP_LIMIT ends it in any case.
#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>
static void press(int code, NSString *c) {
    NSInteger w = NSApp.keyWindow.windowNumber;
    for (int up = 0; up < 2; up++)
        [NSApp postEvent:[NSEvent keyEventWithType:up ? NSEventTypeKeyUp : NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime
            windowNumber:w context:nil characters:c charactersIgnoringModifiers:c isARepeat:NO keyCode:(unsigned short)code] atStart:NO];
}
static dispatch_source_t g_t;
static void flood(const char *what, bool until, void (^then)(void)) {
    if (!NSApp.keyWindow) { printf("%s: no key window\n", what); fflush(stdout); exit(3); }
    NSTimeInterval from = NSProcessInfo.processInfo.systemUptime;
    for (int i = 0; i < 300; i++) press(kVK_ANSI_X, @"x");
    press(kVK_Tab, @"\t");
    g_t = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(g_t, DISPATCH_TIME_NOW, NSEC_PER_MSEC, 0);
    dispatch_source_set_event_handler(g_t, ^{
        if ((bool)IsSecureEventInputEnabled() != until) return;
        dispatch_source_cancel(g_t);
        printf("%s: 300 letters in %.0f ms\n", what, (NSProcessInfo.processInfo.systemUptime - from) * 1000); fflush(stdout);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 700 * NSEC_PER_MSEC), dispatch_get_main_queue(), then);
    });
    dispatch_resume(g_t);
}
void typep_start(unsigned tab_first);
void typep_start(unsigned tab_first) {
    alarm(30);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1500 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        if (tab_first) press(kVK_Tab, @"\t");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 700 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            flood("plain", true, ^{ flood("secret", false, ^{ [NSApp terminate:nil]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ exit(0); }); }); });
        });
    });
}
