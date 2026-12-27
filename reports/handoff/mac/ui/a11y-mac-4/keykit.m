// keykit.dylib : in a program of mine only. Reads lines from the pipe KEYKIT: "hold CODE N" is one key-down, after 0.5 s N key-downs that say they are repeats, 1/30 s apart, and the key-up.
// Such events cannot come from outside: a repeat posted by CGEventPostToPid never arrives (keyrx.m). Says to KEYKIT.out how many AppKit then handed to the program.
#import <Cocoa/Cocoa.h>
#include <objc/runtime.h>
static int downs, repeats; static FILE *out;
static NSWindow *front(void) { NSWindow *b = getenv("KEYKIT_KEY") ? nil : NSApp.keyWindow; if (b) return b; for (NSWindow *w in NSApp.orderedWindows) if (w.isVisible && w.canBecomeKeyWindow && w.frame.size.height > 200) return w; return nil; }
static void key(NSEventType t, unsigned short k, BOOL again) {
    NSString *c = k == 36 ? @"\r" : k == 49 ? @" " : k == 51 ? @"\x7f" : k == 53 ? @"\x1b" : k == 48 ? @"\t" : @"";
    dispatch_async(dispatch_get_main_queue(), ^{ [NSApp postEvent:[NSEvent keyEventWithType:t location:NSZeroPoint modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:front().windowNumber context:nil characters:c charactersIgnoringModifiers:c isARepeat:again keyCode:k] atStart:NO]; });
}
__attribute__((constructor)) static void start(void) {
    const char *p = getenv("KEYKIT"); if (!p) return; NSString *path = @(p); unsetenv("DYLD_INSERT_LIBRARIES");
    out = fopen([path stringByAppendingString:@".out"].UTF8String, "w"); if (!out) return;
    // Counted where any program, with NSApp's own loop or not, takes its events from the queue.
    SEL s = @selector(nextEventMatchingMask:untilDate:inMode:dequeue:); Method m = class_getInstanceMethod(NSApplication.class, s);
    NSEvent *(*was)(id, SEL, NSEventMask, NSDate *, NSString *, BOOL) = (void *)method_getImplementation(m);
    method_setImplementation(m, imp_implementationWithBlock(^NSEvent *(id me, NSEventMask k, NSDate *d, NSString *o, BOOL q) { NSEvent *e = was(me, s, k, d, o, q); if (q && e.type == NSEventTypeKeyDown) { downs++; if (e.isARepeat) repeats++; } return e; }));
    // KEYKIT_KEY: the program is told that it is active and that its front window has the keyboard, so that it takes keys as if in front; nothing changes for other programs.
    if (getenv("KEYKIT_KEY")) {
        method_setImplementation(class_getInstanceMethod(NSApplication.class, @selector(isActive)), imp_implementationWithBlock(^BOOL(id me) { (void)me; return YES; }));
        method_setImplementation(class_getInstanceMethod(NSApplication.class, @selector(keyWindow)), imp_implementationWithBlock(^NSWindow *(id me) { (void)me; return front(); }));
        method_setImplementation(class_getInstanceMethod(NSWindow.class, @selector(isKeyWindow)), imp_implementationWithBlock(^BOOL(NSWindow *me) { return me == front(); }));
    }
    // Opens without taking the front from whoever works here (KEYKIT_FRONT lets it).
    if (!getenv("KEYKIT_FRONT")) for (NSString *n in @[@"activateIgnoringOtherApps:", @"activate"]) { Method x = class_getInstanceMethod(NSApplication.class, NSSelectorFromString(n)); if (x) method_setImplementation(x, imp_implementationWithBlock(^(id me, BOOL b) { (void)me; (void)b; })); }
    [NSThread detachNewThreadWithBlock:^{ for (;;) { FILE *f = fopen(path.UTF8String, "r"); if (!f) return; char l[200]; while (fgets(l, sizeof l, f)) { int k, n; if (sscanf(l, "hold %d %d", &k, &n) != 2) continue;
        downs = repeats = 0; if (n >= 0) { key(NSEventTypeKeyDown, (unsigned short)k, NO); if (n) usleep(500000); } else n = -n; /* below 0: repeats alone, the press having gone to what was there before */ for (int i = 0; i < n; i++) { key(NSEventTypeKeyDown, (unsigned short)k, YES); usleep(33333); }
        key(NSEventTypeKeyUp, (unsigned short)k, NO); usleep(150000); __block BOOL a = NO, w = NO; dispatch_sync(dispatch_get_main_queue(), ^{ a = NSApp.isActive; w = NSApp.keyWindow != nil; });
        fprintf(out, "key %d: %d key-downs came, %d of them repeats; program active %d, has a key window %d\n", k, downs, repeats, a, w); fflush(out); } fclose(f); } }];
}
