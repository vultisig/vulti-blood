// keyrx : a window of its own, never active; posts Delete down + 10 repeats to itself and says what AppKit hands over. MODE 1: kCGEventSourceStateID private + flag; 0: NULL source + flag; 2: NULL source, no flag
#import <Cocoa/Cocoa.h>
@interface V : NSView @end
@implementation V
- (BOOL)acceptsFirstResponder { return YES; }
- (void)keyDown:(NSEvent *)e { printf("down %d repeat %d; ", e.keyCode, e.isARepeat); fflush(stdout); }
- (void)keyUp:(NSEvent *)e { printf("up %d; ", e.keyCode); fflush(stdout); }
@end
int main(int c, char **v) { @autoreleasepool { [NSApplication sharedApplication]; NSApp.activationPolicy = NSApplicationActivationPolicyAccessory;
    NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(20, 20, 160, 60) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO]; V *k = [V new]; w.contentView = k; [w makeFirstResponder:k]; [w orderBack:nil];
    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown | NSEventMaskKeyUp handler:^NSEvent *(NSEvent *e) { printf("monitor %s repeat %d; ", e.type == NSEventTypeKeyDown ? "down" : "up", e.type == NSEventTypeKeyDown && e.isARepeat); fflush(stdout); return e; }];
    int m = atoi(v[1]);
    dispatch_after(dispatch_time(0, NSEC_PER_SEC), dispatch_get_global_queue(0, 0), ^{ CGEventSourceRef s = m == 1 ? CGEventSourceCreate(kCGEventSourceStatePrivate) : NULL;
        for (int i = 0; i < 6; i++) { CGEventRef e = CGEventCreateKeyboardEvent(s, 51, true); if (i && m < 2) CGEventSetIntegerValueField(e, kCGKeyboardEventAutorepeat, 1); CGEventPostToPid(getpid(), e); CFRelease(e); usleep(33000); }
        CGEventRef u = CGEventCreateKeyboardEvent(s, 51, false); CGEventPostToPid(getpid(), u); usleep(300000); puts(""); exit(0); });
    [NSApp run]; } }
