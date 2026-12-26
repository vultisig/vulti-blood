// Works and judges the system probe from inside the process, on the main run loop, which Blood's
// event wait runs. `sysprobe check` prints one line for each step and ends with the count;
// `sysprobe memory` prints the figures of reports/handoff/mac/ui/system.md, section 4.
#import <Cocoa/Cocoa.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#include <mach/mach.h>
#include <stdint.h>

uint64_t blood_mac_surface_attach(uint64_t host, uint32_t slot, void *view);
uint64_t blood_mac_surface_tab(uint64_t host, uint32_t backwards);
void *blood_mac_nswindow(uint64_t host);
uint64_t blood_ui_post_event(uint64_t host, uint64_t kind, uint64_t mods, int64_t a, int64_t b);

static NSMutableArray<NSString *> *g_notes;
static uint64_t g_host, g_tick;
static int g_bad, g_good;
static NSTextView *g_native;

uint64_t probe_mode(void) {
    NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
    if ([args containsObject:@"check"]) return 1;
    if ([args containsObject:@"frames"]) return 3;
    return [args containsObject:@"memory"] ? 2 : 0;
}
uint64_t probe_tick_ms(void) { return g_tick; }
void probe_note(const uint8_t *p, uint64_t n) {
    @autoreleasepool {
        NSString *s = [[NSString alloc] initWithBytes:p length:n encoding:NSUTF8StringEncoding];
        if (!g_notes) g_notes = [NSMutableArray array];
        [g_notes addObject:s ? s : @"?"];
        printf("    note: %s\n", s.UTF8String);
        fflush(stdout);
    }
}

static void verdict(NSString *what, bool ok) {
    printf("%s  %s\n", ok ? "ok  " : "FAIL", what.UTF8String);
    fflush(stdout);
    if (ok) g_good++; else g_bad++;
}
static bool noted(NSString *s) { return [g_notes containsObject:s]; }
static NSWindow *window(void) { return (__bridge NSWindow *)blood_mac_nswindow(g_host); }
static NSView *canvas(void) {
    for (NSView *v in window().contentView.subviews) if ([NSStringFromClass(v.class) isEqual:@"UiMetalView"]) return v;
    return nil;
}
static NSMenuItem *item(NSMenu *m, NSString *title) {
    for (NSMenuItem *i in m.itemArray) {
        if ([i.title isEqual:title]) return i;
        NSMenuItem *in_sub = i.submenu ? item(i.submenu, title) : nil;
        if (in_sub) return in_sub;
    }
    return nil;
}
static void choose(NSMenuItem *i) { if (i) [i.menu performActionForItemAtIndex:[i.menu indexOfItem:i]]; }
static void key(NSString *c, unsigned short code, NSEventModifierFlags f) {
    [NSApp postEvent:[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:f timestamp:NSProcessInfo.processInfo.systemUptime
                                  windowNumber:window().windowNumber context:nil characters:c charactersIgnoringModifiers:c isARepeat:NO keyCode:code] atStart:NO];
}
// Points of Blood's page, counted from the top left, as the window counts them.
static NSPoint at(double x, double y) { return [canvas() convertPoint:NSMakePoint(x, y) toView:nil]; }
static void mouse(NSEventType t, double x, double y) {
    [NSApp postEvent:[NSEvent mouseEventWithType:t location:at(x, y) modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime
                                    windowNumber:window().windowNumber context:nil eventNumber:0 clickCount:1 pressure:1] atStart:NO];
}

// A drag from another program, as far as a destination sees it.
@interface FakeDrag : NSObject <NSDraggingInfo>
@property NSPoint draggingLocation;
@property(strong) NSPasteboard *draggingPasteboard;
@property NSDraggingFormation draggingFormation;
@property BOOL animatesToDestination;
@property NSInteger numberOfValidItemsForDrop;
@end
@implementation FakeDrag
- (NSWindow *)draggingDestinationWindow { return window(); }
- (NSDragOperation)draggingSourceOperationMask { return NSDragOperationCopy; }
- (NSPoint)draggedImageLocation { return self.draggingLocation; }
- (NSImage *)draggedImage { return nil; }
- (id)draggingSource { return nil; }
- (NSInteger)draggingSequenceNumber { return 1; }
- (void)slideDraggedImageTo:(NSPoint)p { (void)p; }
- (NSArray<NSString *> *)namesOfPromisedFilesDroppedAtDestination:(NSURL *)u { (void)u; return nil; }
- (void)enumerateDraggingItemsWithOptions:(NSDraggingItemEnumerationOptions)o forView:(NSView *)v classes:(NSArray<Class> *)c
                            searchOptions:(NSDictionary<NSPasteboardReadingOptionKey, id> *)s
                               usingBlock:(void (^)(NSDraggingItem *, NSInteger, BOOL *))b { (void)o; (void)v; (void)c; (void)s; (void)b; }
- (NSSpringLoadingHighlight)springLoadingHighlight { return NSSpringLoadingHighlightNone; }
- (void)resetSpringLoading {}
@end

static FakeDrag *fake(double x, double y) {
    static NSPasteboard *board;
    if (!board) {
        board = [NSPasteboard pasteboardWithUniqueName];
        [board clearContents];
        [board writeObjects:@[ [NSURL fileURLWithPath:@"/etc/hosts"], [NSURL fileURLWithPath:@"/etc/shells"] ]];
    }
    FakeDrag *d = [[FakeDrag alloc] init];
    d.draggingLocation = at(x, y);
    d.draggingPasteboard = board;
    return d;
}

static NSMutableArray<void (^)(void)> *g_steps;
static void later(double s, void (^b)(void)) {
    // Common modes: a menu's own loop runs these too.
    NSTimer *t = [NSTimer timerWithTimeInterval:s repeats:NO block:^(NSTimer *x) { (void)x; b(); }];
    [NSRunLoop.mainRunLoop addTimer:t forMode:NSRunLoopCommonModes];
}
static void step(void (^b)(void)) { [g_steps addObject:[b copy]]; }
static void go(void) {
    if (g_steps.count == 0) return;
    void (^b)(void) = g_steps.firstObject;
    [g_steps removeObjectAtIndex:0];
    b();
    later(0.35, ^{ go(); });
}

static double footprint(void) {
    task_vm_info_data_t i;
    mach_msg_type_number_t n = TASK_VM_INFO_COUNT;
    if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&i, &n) != KERN_SUCCESS) return -1;
    return i.phys_footprint / 1048576.0;
}

uint64_t probe_memory_kb(void) { return (uint64_t)(footprint() * 1024.0); }

// ---- check ----

static NSRect native_frame(void) { return [canvas() convertRect:g_native.bounds fromView:g_native]; }

static void plan_check(void) {
    static __weak NSMenu *open;
    static NSRect before;
    [NSNotificationCenter.defaultCenter addObserverForName:NSMenuDidBeginTrackingNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
        NSMenu *m = n.object;
        if (!item(m, @"Copy login 2")) return;
        open = m;
        later(0.3, ^{
            verdict(@"pop-up menu: a disabled item is disabled", !item(open, @"Not now").isEnabled);
            choose(item(open, @"Copy login 2"));
            [open cancelTracking];
        });
    }];
    step(^{
        NSArray *want = @[ @"Edit", @"Vault", @"Window" ];
        NSArray *got = [NSApp.mainMenu.itemArray valueForKeyPath:@"submenu.title"];
        verdict(@"menu bar: the app's four menus, no others", got.count == 4 && [[got subarrayWithRange:NSMakeRange(1, 3)] isEqual:want]);
        key(@"l", 37, NSEventModifierFlagCommand);
    });
    step(^{ verdict(@"menu bar: Cmd+L reaches the app", noted(@"lock")); key(@"g", 5, NSEventModifierFlagCommand); });
    step(^{
        verdict(@"menu bar: Cmd+G, an item of the app's in the Edit menu, while Blood has the keyboard", noted(@"german true"));
        verdict(@"menu bar: titles follow the app's language", item(NSApp.mainMenu, @"Sperren") && item(NSApp.mainMenu, @"Kopieren") && !item(NSApp.mainMenu, @"Lock"));
        verdict(@"menu bar: the tick is on", item(NSApp.mainMenu, @"Deutsch").state == NSControlStateValueOn);
        choose(item(NSApp.mainMenu, @"Deutsch"));
    });
    step(^{ verdict(@"menu bar: an item chosen with the mouse path", noted(@"german false")); });
    step(^{
        // The status item's window is this process's own; its button holds the menu.
        NSMenu *m = nil;
        for (NSWindow *w in NSApp.windows) {
            if (![NSStringFromClass(w.class) containsString:@"StatusBar"]) continue;
            @try { m = [(NSStatusItem *)[w valueForKey:@"statusItem"] menu]; } @catch (NSException *e) { printf("    %s\n", e.reason.UTF8String); }
        }
        choose(item(m, @"From the status item"));
    });
    step(^{ verdict(@"status item: there, and an item of it reaches the app", noted(@"status")); });
    step(^{
        // Login 2: the list starts at 44 + three lines + 60 + 40 + 28 and their gaps; ask Blood for the row it hit.
        double y = native_frame().origin.y - 18.0;
        mouse(NSEventTypeRightMouseDown, 60, y);
        mouse(NSEventTypeRightMouseUp, 60, y);
    });
    step(^{});
    step(^{});
    step(^{
        verdict(@"right-click: names the row under it", noted(@"menu row=2"));
        verdict(@"pop-up menu: the choice reaches the app, then the closing", noted(@"copy row=2") && noted(@"menu closed")
            && [g_notes indexOfObject:@"copy row=2"] < [g_notes indexOfObject:@"menu closed"]);
        NSApp.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    });
    step(^{ NSApp.appearance = [NSAppearance appearanceNamed:NSAppearanceNameAqua]; });
    step(^{
        bool dark = false, light = false;
        for (NSString *n in g_notes) {
            dark |= [n hasPrefix:@"look dark=true"];
            light |= [n hasPrefix:@"look dark=false"];
        }
        // Whichever the system is in, one of the two is a change.
        verdict(@"look: a change is reported", dark || light);
        verdict(@"look: the window follows", [[window().effectiveAppearance bestMatchFromAppearancesWithNames:@[ NSAppearanceNameAqua, NSAppearanceNameDarkAqua ]] isEqual:NSAppearanceNameAqua]);
        NSApp.appearance = nil;
        [NSApp.delegate application:NSApp openURLs:@[ [NSURL URLWithString:@"sysprobe://pair?x=1"], [NSURL fileURLWithPath:@"/etc/hosts"] ]];
    });
    step(^{
        verdict(@"opened link reaches the app whole", noted(@"link sysprobe://pair?x=1"));
        verdict(@"opened file reaches the app", noted(@"file /etc/hosts"));
        (void)[(id)canvas() draggingEntered:fake(100, 150)];
    });
    step(^{
        verdict(@"files dragged over a view that takes them: the pointer may say so", [(id)canvas() draggingUpdated:fake(100, 150)] == NSDragOperationCopy && noted(@"over"));
        (void)[(id)canvas() draggingUpdated:fake(100, 500)];
    });
    step(^{
        verdict(@"files dragged elsewhere: refused, and the view is told", [(id)canvas() draggingUpdated:fake(100, 500)] == NSDragOperationNone && noted(@"away"));
        (void)[(id)canvas() draggingUpdated:fake(100, 150)];
    });
    step(^{ (void)[(id)canvas() performDragOperation:fake(100, 150)]; });
    step(^{
        bool two = false;
        for (NSString *n in g_notes) two |= [n hasPrefix:@"dropped 2 /"] && [n hasSuffix:@"/etc/hosts"];
        verdict(@"dropped files: both paths, in order", two);
        before = native_frame();
        verdict(@"native view: shown in its slot, 90 points high", !g_native.isHiddenOrHasHiddenAncestor && fabs(before.size.height - 90) < 1 && before.size.width > 300);
        blood_ui_post_event(g_host, 3, 0, 60 * 16, (int64_t)((before.origin.y - 18) * 16));
        blood_ui_post_event(g_host, 6, 0, 0, -30 * 16);
    });
    step(^{});
    step(^{
        double moved = before.origin.y - native_frame().origin.y;
        printf("    native view moved %.1f points for a wheel step of 30\n", moved);
        verdict(@"native view: scrolls with the page", moved > 1);
        blood_ui_post_event(g_host, 6, 0, 0, -2000 * 16);
    });
    step(^{});
    step(^{
        verdict(@"native view: hidden when scrolled away", g_native.isHiddenOrHasHiddenAncestor);
        blood_ui_post_event(g_host, 6, 0, 0, 2000 * 16);
    });
    step(^{});
    step(^{
        [window() setContentSize:NSMakeSize(900, 560)];
    });
    step(^{});
    step(^{
        verdict(@"native view: back, and as wide as the resized page", !g_native.isHiddenOrHasHiddenAncestor && fabs(native_frame().size.width - 860) < 2);
        [window() makeFirstResponder:g_native];
        verdict(@"native view: takes the keyboard", window().firstResponder == g_native);
        (void)blood_mac_surface_tab(g_host, 0);
        verdict(@"native view: Tab gives it back to Blood", window().firstResponder == canvas());
        printf("%d ok, %d failed\n", g_good, g_bad);
        fflush(stdout);
        exit(g_bad ? 1 : 0);
    });
}

// ---- memory ----

static void sample(const char *phase) {
    CGSize px = CGSizeZero;
    for (CALayer *l in @[ canvas().layer ]) if ([l isKindOfClass:CAMetalLayer.class]) px = ((CAMetalLayer *)l).drawableSize;
    printf("%-26s footprint %6.1f MB   Metal %6.1f MB   one drawable %5.1f MB\n", phase, footprint(),
           MTLCreateSystemDefaultDevice().currentAllocatedSize / 1048576.0, px.width * px.height * 4 / 1048576.0);
    fflush(stdout);
}

static void phase(double start, const char *name, uint64_t tick, NSSize size) {
    later(start, ^{ g_tick = tick; if (size.width > 0) [window() setContentSize:size]; });
    later(start + 9.5, ^{ sample(name); });
}

// A window that only clears itself through Metal, once a second: no Blood in it. What the footprint
// gains here belongs to Metal and its driver, whoever draws.
static void bare_window(void) {
    static NSWindow *win;
    static CAMetalLayer *layer;
    static id<MTLCommandQueue> queue;
    win = [[NSWindow alloc] initWithContentRect:NSMakeRect(100, 100, 1400, 900) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
    win.releasedWhenClosed = NO;
    win.title = @"Bare Metal";
    id<MTLDevice> dev = MTLCreateSystemDefaultDevice();
    queue = [dev newCommandQueue];
    layer = [CAMetalLayer layer];
    layer.device = dev;
    layer.pixelFormat = MTLPixelFormatBGRA8Unorm_sRGB;
    layer.drawableSize = CGSizeMake(1400 * win.backingScaleFactor, 900 * win.backingScaleFactor);
    win.contentView.layer = layer;
    win.contentView.wantsLayer = YES;
    [win orderFront:nil];
    [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *t) {
        (void)t;
        @autoreleasepool {
            id<CAMetalDrawable> d = [layer nextDrawable];
            if (!d) return;
            MTLRenderPassDescriptor *p = [MTLRenderPassDescriptor renderPassDescriptor];
            p.colorAttachments[0].texture = d.texture;
            p.colorAttachments[0].loadAction = MTLLoadActionClear;
            p.colorAttachments[0].storeAction = MTLStoreActionStore;
            id<MTLCommandBuffer> cb = [queue commandBuffer];
            [[cb renderCommandEncoderWithDescriptor:p] endEncoding];
            [cb presentDrawable:d];
            [cb commit];
        }
    }];
}

static void plan_memory(void) {
    const NSSize same = { 0, 0 }, big = { 1400, 900 };
    phase(0, "still, 700x560", 0, same);
    phase(10, "1 tick a second", 1000, same);
    phase(20, "8 ticks a second", 125, same);
    phase(30, "still again", 0, same);
    phase(40, "still, 1400x900", 0, big);
    phase(50, "1 tick a second, 1400x900", 1000, same);
    phase(60, "still again, 1400x900", 0, same);
    // What the figure is made of, while it is high.
    later(58, ^{
        NSTask *t = [[NSTask alloc] init];
        t.executableURL = [NSURL fileURLWithPath:@"/usr/bin/vmmap"];
        t.arguments = @[ @"-summary", [NSString stringWithFormat:@"%d", getpid()] ];
        [t launchAndReturnError:nil];
    });
    later(70, ^{ bare_window(); });
    phase(70, "Blood still, bare window 1/s", 0, same);
    later(81, ^{ exit(0); });
}

void probe_start(uint64_t host) {
    @autoreleasepool {
        g_host = host;
        g_steps = [NSMutableArray array];
        g_native = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 0, 100, 90)];
        g_native.string = @"A native text view in a slot of Blood's page. Type here, in Japanese too.";
        if (probe_mode() != 2) verdict(@"native view: attached", blood_mac_surface_attach(host, 7, (__bridge void *)g_native) == 1);
        if (probe_mode() == 1) { plan_check(); later(1.0, ^{ go(); }); }
        if (probe_mode() == 2) plan_memory();
    }
}
