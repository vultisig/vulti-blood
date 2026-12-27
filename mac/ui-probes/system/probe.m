// Works and judges the system probe from inside the process, on the main run loop, which Blood's
// event wait runs. `sysprobe check` prints one line for each step and ends with the count;
// `sysprobe window` only shows the page, with changes to its layers for memory.sh.
#define __STDC_WANT_LIB_EXT1__ 1 // memset_s
#import <Cocoa/Cocoa.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#include <objc/runtime.h>
#include <objc/message.h>
#include <mach/mach.h>
#include <mach/mach_vm.h>
#include <sys/sysctl.h>
#include <unistd.h>
#include "gputrace.h"
#include <stdint.h>

uint64_t blood_mac_surface_attach(uint64_t host, uint32_t slot, void *view);
uint64_t blood_mac_surface_tab(uint64_t host, uint32_t backwards);
void *blood_mac_nswindow(uint64_t host);
uint64_t blood_ui_post_event(uint64_t host, uint64_t kind, uint64_t mods, int64_t a, int64_t b);

static NSMutableArray<NSString *> *g_notes;
static uint64_t g_host;
static int g_bad, g_good;
static NSTextView *g_native;

static bool g_last_step;
static void finish(bool quit);

// ---- pictures: a PNG with 48 marked bytes behind its end, which are nowhere in the clear ----

static const uint8_t HIDDEN[48] = {
    0, 43, 109, 123, 45, 22, 110, 121, 42, 2, 99, 124, 44, 14, 104, 63, 8, 98, 26, 49, 23, 111, 127, 52,
    24, 105, 4, 50, 16, 108, 112, 57, 28, 107, 114, 61, 30, 106, 115, 41, 27, 5, 35, 13, 113, 47, 11, 103 };
#define HIDE 0x5Au
#define PICTURE_BYTES 70000u

uint64_t probe_picture(uint8_t *out, uint64_t cap) {
    if (!out || cap < PICTURE_BYTES) return PICTURE_BYTES;
    @autoreleasepool {
        NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:64 pixelsHigh:64 bitsPerSample:8 samplesPerPixel:4
            hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
        for (int y = 0; y < 64; y++) for (int x = 0; x < 64; x++) {
            const uint8_t teal[4] = { 48, 176, 199, 255 }, white[4] = { 255, 255, 255, 255 };
            memcpy(rep.bitmapData + y * rep.bytesPerRow + x * 4, (x ^ y) & 8 ? teal : white, 4);
        }
        NSData *png = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        memset(out, 0, PICTURE_BYTES);
        if (png.length > 60000u) return 0;
        memcpy(out, png.bytes, png.length);
    }
    for (int i = 0; i < 48; i++) out[60000 + i] = (uint8_t)(HIDDEN[i] ^ HIDE);
    return PICTURE_BYTES;
}
static NSData *marked(void) {
    NSMutableData *d = [NSMutableData dataWithLength:PICTURE_BYTES];
    (void)probe_picture(d.mutableBytes, d.length);
    return d;
}
// How often one of the mark's six pieces of 8 bytes is in writable memory of this process. Says of
// each region with some what the system calls it (`vmmap` prints the same names): 1 to 12 is malloc.
uint64_t probe_search(void) {
    enum { STEP = 1 << 20 };
    static uint8_t buf[STEP + 7];
    const uint64_t mine = (uint64_t)buf;
    // Read anew each time: else the compiler turns the comparison round and keeps the mark itself on the stack, where the
    // search then finds it.
    static volatile uint64_t hide = 0x0101010101010101ull * HIDE;
    uint64_t want[6], found = 0, seen = 0;
    memcpy(want, HIDDEN, 48);
    mach_vm_address_t at = 0;
    for (;;) {
        mach_vm_size_t size = 0;
        natural_t depth = 64;
        vm_region_submap_info_data_64_t info;
        mach_msg_type_number_t n = VM_REGION_SUBMAP_INFO_COUNT_64;
        if (mach_vm_region_recurse(mach_task_self(), &at, &size, &depth, (vm_region_recurse_info_t)&info, &n) != KERN_SUCCESS) break;
        bool look = (info.protection & (VM_PROT_READ | VM_PROT_WRITE)) == (VM_PROT_READ | VM_PROT_WRITE) && info.pages_resident > 0;
        uint64_t before = found;
        for (uint64_t p = at; look && p < at + size; p += STEP) {
            uint64_t len = MIN((uint64_t)STEP + 7, at + size - p);
            mach_vm_size_t got = 0;
            if (mach_vm_read_overwrite(mach_task_self(), p, len, mine, &got) != KERN_SUCCESS || got < 8) continue;
            seen += got;
            for (uint64_t i = 0; i + 8 <= got; i++) {
                if (p + i >= mine && p + i < mine + sizeof(buf)) continue;
                uint64_t v;
                memcpy(&v, buf + i, 8);
                v ^= hide;
                for (int k = 0; k < 6; k++) found += v == want[k];
            }
        }
        if (found > before) printf("    %llu pieces at 0x%llx, %llu KB, region kind %u, share mode %u\n", found - before, at, size >> 10, info.user_tag, info.share_mode);
        at += size;
    }
    memset_s(buf, sizeof(buf), 0, sizeof(buf));
    printf("    searched %.0f MB\n", seen / 1048576.0);
    return found;
}

static NSString *option(NSString *name, NSString *otherwise);

// ---- start: where the time goes until the first frame ----

static double born(pid_t pid) {
    struct kinfo_proc p;
    size_t len = sizeof(p);
    int who[4] = { CTL_KERN, KERN_PROC, KERN_PROC_PID, pid };
    if (sysctl(who, 4u, &p, &len, NULL, 0u) != 0 || len == 0u) return 0;
    return (double)p.kp_proc.p_starttime.tv_sec + (double)p.kp_proc.p_starttime.tv_usec / 1e6;
}
__attribute__((constructor)) static void first_code(void) {
    if (!getenv("BLOOD_UI_START")) return;
    fprintf(stderr, "start %.2f the program's own first code\n", 1e3 * (NSDate.date.timeIntervalSince1970 - born(getpid())));
}
static bool on_screen(pid_t pid) {
    NSArray *all = CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly | kCGWindowListExcludeDesktopElements, kCGNullWindowID));
    for (NSDictionary *w in all) {
        NSDictionary *box = w[(id)kCGWindowBounds];
        if ([w[(id)kCGWindowOwnerPID] intValue] == pid && [box[@"Width"] doubleValue] > 300 && [w[(id)kCGWindowAlpha] doubleValue] > 0) return true;
    }
    return false;
}
// One start of this program from `exe`: its lines, and when the window server showed its window.
static NSArray<NSArray *> *one_start(NSURL *exe, bool beside) {
    NSTask *t = [[NSTask alloc] init];
    NSPipe *said = [NSPipe pipe];
    NSMutableDictionary *env = [NSProcessInfo.processInfo.environment mutableCopy];
    env[@"BLOOD_UI_START"] = @"1";
    // The toolkit then makes Metal's part on another thread while AppKit starts.
    env[@"BLOOD_UI_METAL_EARLY"] = beside ? @"1" : @"0";
    t.executableURL = exe;
    t.arguments = @[ @"window", @"for=0" ];
    t.environment = env;
    t.standardError = said;
    t.standardOutput = NSFileHandle.fileHandleWithNullDevice;
    if (![t launchAndReturnError:nil]) return nil;
    const double at = born(t.processIdentifier), until = at + 10;
    double seen = 0;
    while (seen == 0 && t.isRunning && NSDate.date.timeIntervalSince1970 < until) {
        if (on_screen(t.processIdentifier)) seen = 1e3 * (NSDate.date.timeIntervalSince1970 - at);
        else usleep(1000);
    }
    usleep(500000);
    [t terminate];
    NSString *text = [[NSString alloc] initWithData:[said.fileHandleForReading readDataToEndOfFile] encoding:NSUTF8StringEncoding];
    [t waitUntilExit];
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *l in [text componentsSeparatedByString:@"\n"]) {
        NSArray<NSString *> *w = [l componentsSeparatedByString:@" "];
        if (w.count < 3 || ![w[0] isEqual:@"start"]) continue;
        [out addObject:@[ [[w subarrayWithRange:NSMakeRange(2, w.count - 2)] componentsJoinedByString:@" "], @(w[1].doubleValue) ]];
    }
    if (seen > 0) [out addObject:@[ @"SEEN: the window server shows the window", @(seen) ]];
    return out;
}
static double middle(NSArray<NSNumber *> *a) {
    a = [a sortedArrayUsingSelector:@selector(compare:)];
    return a.count ? a[a.count / 2].doubleValue : NAN;
}
static void time_starts(void) {
    setvbuf(stdout, NULL, _IOLBF, 0);
    NSURL *me = NSBundle.mainBundle.executableURL;
    NSFileManager *fm = NSFileManager.defaultManager;
    NSArray<NSString *> *kinds = @[ @"as usual", @"Metal beside", @"never run", @"never run, beside" ];
    NSMutableArray<NSString *> *steps = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSMutableArray<NSNumber *> *> *times = [NSMutableDictionary dictionary];
    (void)one_start(me, false); // the first after a build is not like the others
    char cache[1024] = { 0 };
    (void)confstr(_CS_DARWIN_USER_CACHE_DIR, cache, sizeof(cache));
    for (int round = 0; round < 9; round++) for (NSUInteger k = 0; k < kinds.count; k++) {
        const bool fresh = k >= 2;
        if (fresh && round % 3 != 0) continue;
        NSURL *exe = me;
        NSString *name = [NSString stringWithFormat:@"sysprobe-fresh-%d-%d-%d", getpid(), round, (int)k];
        // Under a name of its own the driver's store of finished pipelines is empty, as after an install.
        if (fresh) {
            exe = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:name]];
            if (![fm copyItemAtURL:me toURL:exe error:nil]) continue;
        }
        for (NSArray *s in one_start(exe, k % 2 == 1)) {
            if (![steps containsObject:s[0]]) [steps addObject:s[0]];
            NSString *key = [NSString stringWithFormat:@"%lu %@", (unsigned long)k, s[0]];
            if (!times[key]) times[key] = [NSMutableArray array];
            [times[key] addObject:s[1]];
        }
        if (fresh) {
            [fm removeItemAtURL:exe error:nil];
            if (cache[0]) [fm removeItemAtPath:[@(cache) stringByAppendingPathComponent:name] error:nil];
        }
    }
    [steps sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        double x = middle(times[[@"0 " stringByAppendingString:a]]), y = middle(times[[@"0 " stringByAppendingString:b]]);
        if (isnan(x)) x = middle(times[[@"1 " stringByAppendingString:a]]);
        if (isnan(y)) y = middle(times[[@"1 " stringByAppendingString:b]]);
        return x < y ? NSOrderedAscending : x > y ? NSOrderedDescending : NSOrderedSame;
    }];
    printf("milliseconds since the process was made, and since the step before; the middle of 9, 9, 3 and 3 starts\n%-52s %18s %18s %18s %18s\n", "",
        kinds[0].UTF8String, kinds[1].UTF8String, kinds[2].UTF8String, kinds[3].UTF8String);
    double before[4] = { 0 };
    for (NSString *s in steps) {
        printf("%-52s", s.UTF8String);
        for (int k = 0; k < 4; k++) {
            double v = middle(times[[NSString stringWithFormat:@"%d %@", k, s]]);
            if (isnan(v)) { printf(" %18s", "-"); continue; }
            printf(" %9.1f %+8.1f", v, v - before[k]);
            before[k] = v;
        }
        printf("\n");
    }
    exit(0);
}

uint64_t probe_mode(void) {
    NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
    // Another program's part: puts the picture on a pasteboard of its own and goes.
    NSString *board = option(@"put", @"");
    if (board.length > 0) {
        NSPasteboard *b = [NSPasteboard pasteboardWithName:board];
        [b clearContents];
        exit([b setData:marked() forType:NSPasteboardTypePNG] ? 0 : 1);
    }
    // Another program's part again: takes the bytes a picture drag offers. 2: none came, 3: others.
    board = option(@"get", @"");
    if (board.length > 0) {
        NSData *d = [[NSPasteboard pasteboardWithName:board] dataForType:NSPasteboardTypePNG];
        exit(d == nil ? 2 : [d isEqual:marked()] ? 0 : 3);
    }
    // Before anything of the toolkit's: its own starts, timed.
    if ([args containsObject:@"start"]) time_starts();
    // Before Blood makes its window: `sysprobe window trace=1`, for parts.sh.
    static bool traced = false;
    if (!traced && [option(@"trace", @"0") isEqual:@"1"]) { traced = true; gt_start(false); gt_watch_metal(); }
    if ([args containsObject:@"check"]) return 1;
    if ([args containsObject:@"frames"]) return 3;
    if ([args containsObject:@"resize"]) return 4;
    return [args containsObject:@"window"] ? 2 : 0;
}
static NSString *option(NSString *name, NSString *otherwise) {
    for (NSString *a in NSProcessInfo.processInfo.arguments)
        if ([a hasPrefix:[name stringByAppendingString:@"="]]) return [a substringFromIndex:name.length + 1];
    return otherwise;
}
// Read at the start and at each tick, never in between: a still window must get no message at all.
uint64_t probe_unix(void) { return (uint64_t)NSDate.date.timeIntervalSince1970; }
uint64_t probe_tick_ms(void) {
    static double t0;
    double now = CACurrentMediaTime();
    if (t0 == 0) t0 = now;
    return now - t0 > option(@"for", @"7").doubleValue ? 0 : (uint64_t)option(@"tick", @"1000").integerValue;
}
void probe_note(const uint8_t *p, uint64_t n) {
    @autoreleasepool {
        NSString *s = [[NSString alloc] initWithBytes:p length:n encoding:NSUTF8StringEncoding];
        if (!g_notes) g_notes = [NSMutableArray array];
        [g_notes addObject:s ? s : @"?"];
        printf("    note: %s\n", s.UTF8String);
        fflush(stdout);
        if (g_last_step && [s isEqual:@"quit"]) finish(true);
    }
}

static void verdict(NSString *what, bool ok) {
    printf("%s  %s\n", ok ? "ok  " : "FAIL", what.UTF8String);
    fflush(stdout);
    if (ok) g_good++; else g_bad++;
}
static void finish(bool quit) {
    verdict(@"quit with no window open: the app hears of it first", quit);
    [NSWindow removeFrameUsingName:@"sysprobe-help"];
    printf("%d ok, %d failed\n", g_good, g_bad);
    fflush(stdout);
    exit(g_bad ? 1 : 0);
}
static NSWindow *titled(NSString *t) {
    for (NSWindow *w in NSApp.windows) if ([w.title isEqual:t] && w.isVisible) return w;
    return nil;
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

// A pasteboard another process filled, so that what stays in memory here is from reading alone.
static NSPasteboard *picture_board(void) {
    NSString *name = [NSString stringWithFormat:@"sysprobe-%d", getpid()];
    NSTask *t = [[NSTask alloc] init];
    t.executableURL = NSBundle.mainBundle.executableURL;
    t.arguments = @[ [@"put=" stringByAppendingString:name] ];
    if (![t launchAndReturnError:nil]) return nil;
    [t waitUntilExit];
    return t.terminationStatus == 0 ? [NSPasteboard pasteboardWithName:name] : nil;
}
// Leaves no copy of the mark behind.
static NSString *picture_note(void) {
    static uint8_t d[PICTURE_BYTES];
    (void)probe_picture(d, sizeof(d));
    uint64_t sum = 0;
    for (NSUInteger i = 0; i < sizeof(d); i++) sum += d[i];
    memset_s(d, sizeof(d), 0, sizeof(d));
    return [NSString stringWithFormat:@"picture png %u %llu", PICTURE_BYTES, sum];
}
static NSUInteger count_notes(NSString *s) {
    NSUInteger n = 0;
    for (NSString *x in g_notes) n += [x isEqual:s];
    return n;
}
static NSMenuItem *import_item(NSMenu *m) {
    for (NSMenuItem *i in m.itemArray) {
        if ([i.identifier isEqual:NSMenuItemImportFromDeviceIdentifier]) return i;
        NSMenuItem *in_sub = i.submenu ? import_item(i.submenu) : nil;
        if (in_sub) return in_sub;
    }
    return nil;
}
static NSDatePicker *date_picker(NSView *in) {
    if ([in isKindOfClass:NSDatePicker.class]) return (NSDatePicker *)in;
    for (NSView *v in in.subviews) { NSDatePicker *p = date_picker(v); if (p) return p; }
    return nil;
}
static bool shows(NSDatePicker *p, int y, int m, int d) {
    NSDateComponents *c = [p.calendar components:NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay fromDate:p.dateValue];
    return c.year == y && c.month == m && c.day == d;
}
// As a key typed in the field does: the day changes and the field says so.
static void pick(NSDatePicker *p, int y, int m, int d) {
    NSDateComponents *c = [[NSDateComponents alloc] init];
    c.year = y; c.month = m; c.day = d;
    p.dateValue = [p.calendar dateFromComponents:c];
    [p sendAction:p.action to:p.target];
}
// The toolkit's own provider, as a picture drag puts it on the drag pasteboard.
static NSFilePromiseProvider *picture_provider(NSData *bytes) {
    NSObject *promise = [[NSClassFromString(@"UiSysPromise") alloc] init];
    [promise setValue:@"Probe picture.png" forKey:@"name"];
    [promise setValue:@YES forKey:@"isPicture"];
    [promise setValue:bytes forKey:@"picture"];
    NSFilePromiseProvider *p = [[NSClassFromString(@"UiSysPictureProvider") alloc] initWithFileType:@"public.png" delegate:(id)promise];
    p.userInfo = promise;
    return p;
}
static bool written_alone(NSData *bytes) {
    NSURL *dir = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
    NSFileManager *fm = NSFileManager.defaultManager;
    [fm createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:nil];
    NSFilePromiseProvider *p = picture_provider(bytes);
    NSString *name = [p.delegate filePromiseProvider:p fileNameForType:@"public.png"];
    NSURL *to = [dir URLByAppendingPathComponent:name];
    __block bool ok = false;
    [p.delegate filePromiseProvider:p writePromiseToURL:to completionHandler:^(NSError *e) { ok = e == nil; }];
    ok = ok && [[NSData dataWithContentsOfURL:to] isEqual:bytes] && [fm contentsOfDirectoryAtPath:dir.path error:nil].count == 1;
    [fm removeItemAtURL:dir error:nil];
    return ok;
}

@interface ProbeGiver : NSObject <NSPasteboardItemDataProvider>
@property(strong) NSData *bytes;
@end
@implementation ProbeGiver
- (void)pasteboard:(NSPasteboard *)b item:(NSPasteboardItem *)i provideDataForType:(NSPasteboardType)t { (void)b; [i setData:self.bytes forType:t]; }
@end
// Puts `writer` on a pasteboard of its own and has another process take the bytes. Its exit status is in the task once this
// process's run loop has answered it.
static NSTask *offer(NSString *how, id<NSPasteboardWriting> writer, NSData *bytes) {
    static NSMutableArray<NSPasteboard *> *open; // a drag keeps its pasteboard as long
    if (!open) open = [NSMutableArray array];
    NSPasteboard *b = [NSPasteboard pasteboardWithUniqueName];
    [open addObject:b];
    [b clearContents];
    BOOL wrote = [b writeObjects:@[ writer ]];
    printf("    %s: written %d, types", how.UTF8String, wrote);
    for (NSString *t in b.types) printf(" %s", t.UTF8String);
    NSData *here = [b dataForType:NSPasteboardTypePNG];
    printf("; read in this process: %s\n", here == nil ? "nothing" : [here isEqual:bytes] ? "every byte" : "other bytes");
    NSTask *t = [[NSTask alloc] init];
    t.executableURL = NSBundle.mainBundle.executableURL;
    t.arguments = @[ [@"get=" stringByAppendingString:b.name] ];
    return [t launchAndReturnError:nil] ? t : nil;
}
static const char *came(NSTask *t) {
    if (!t) return "no process";
    if (t.isRunning) { [t terminate]; return "still waiting"; }
    return t.terminationStatus == 0 ? "every byte" : t.terminationStatus == 2 ? "nothing" : "other bytes";
}

static NSMutableArray<void (^)(void)> *g_steps;
static void later(double s, void (^b)(void)) {
    // Common modes: a menu's own loop runs these too.
    NSTimer *t = [NSTimer timerWithTimeInterval:s repeats:NO block:^(NSTimer *x) { (void)x; b(); }];
    [NSRunLoop.mainRunLoop addTimer:t forMode:NSRunLoopCommonModes];
}
static void open_link(NSString *l) { [NSApp.delegate application:NSApp openURLs:@[ [NSURL URLWithString:l] ]]; }
// Which of the window's views lies where: the place of the one that holds or is `v`, -1 for none.
static NSInteger layer_of(NSView *v) {
    NSInteger i = 0;
    for (NSView *sub in window().contentView.subviews) { if (v && [v isDescendantOf:sub]) return i; i++; }
    return -1;
}
static NSView *overlay_view(void) {
    for (NSView *v in window().contentView.subviews) if ([NSStringFromClass(v.class) isEqual:@"UiOverlayMetalView"] && !v.isHidden) return v;
    return nil;
}
// The ring and the number that Core Animation runs, nil while Blood draws them.
static NSView *countdown_view(void) {
    for (NSView *v in canvas().subviews)
        if ([NSStringFromClass(v.class) isEqual:@"UiSpinView"] && v.layer.sublayers.count == 2 && [v.layer.sublayers[0] isKindOfClass:[CAShapeLayer class]]) return v;
    return nil;
}
// The box with the system's caret, nil while Blood draws its own.
static NSView *caret_box(void) {
    for (NSView *v in canvas().subviews) if ([NSStringFromClass(v.class) isEqual:@"UiCaretBox"] && v.subviews.count == 1) return v;
    return nil;
}
// The buttons and the field of the alert on the window, from the left.
static NSArray<NSView *> *alert_parts(Class kind) {
    NSMutableArray<NSView *> *found = [NSMutableArray array], *todo = [NSMutableArray array];
    NSView *all = window().attachedSheet.contentView;
    if (all) [todo addObject:all];
    while (todo.count > 0) {
        NSView *v = todo.lastObject;
        [todo removeLastObject];
        if (v.isHiddenOrHasHiddenAncestor) continue;
        if ([v isKindOfClass:kind] && (kind != NSTextField.class || ((NSTextField *)v).isEditable) && (kind != NSButton.class || ((NSButton *)v).title.length > 0)) [found addObject:v];
        [todo addObjectsFromArray:v.subviews];
    }
    [found sortUsingComparator:^NSComparisonResult(NSView *a, NSView *b) {
        double x = [a convertRect:a.bounds toView:nil].origin.x, y = [b convertRect:b.bounds toView:nil].origin.x;
        return x < y ? NSOrderedAscending : x > y ? NSOrderedDescending : NSOrderedSame;
    }];
    return found;
}
static NSButton *alert_button(NSString *title) {
    for (NSView *b in alert_parts(NSButton.class)) if ([((NSButton *)b).title isEqual:title]) return (NSButton *)b;
    return nil;
}
static double g_ring_off;
static NSMutableSet *g_faces;
static void watch_countdown(void) {
    NSView *v = countdown_view();
    if (!v) return;
    CAShapeLayer *arc = (CAShapeLayer *)v.layer.sublayers[0].presentationLayer;
    double in = fmod(NSDate.date.timeIntervalSince1970, 30.0), k = floor(in), part = in - k;
    double want = k == 0 ? 1.0 : (30.0 - k + (part < 0.25 ? 1.0 - part * 4.0 : 0.0)) / 30.0;
    if (k == 0 && part < 0.3) return; // it runs all the way round then
    g_ring_off = fmax(g_ring_off, fabs(arc.strokeEnd - want));
    id face = v.layer.sublayers[1].presentationLayer.contents;
    if (face) [g_faces addObject:[NSValue valueWithPointer:(__bridge const void *)face]];
}
// How opaque the native view is, looked at 12 times in a quarter of a second.
static double g_faint, g_full, g_low, g_high;
static bool g_touched;
static NSView *hit(NSPoint in_window);
static void watch_fade(void) {
    g_faint = 1.0; g_full = 0.0; g_low = 1e9; g_high = -1e9; g_touched = false;
    for (int i = 1; i <= 12; i++) later(0.02 * i, ^{
        NSView *box = g_native.superview;
        if (!box || g_native.isHiddenOrHasHiddenAncestor) return;
        g_faint = fmin(g_faint, box.alphaValue);
        g_full = fmax(g_full, box.alphaValue);
        g_low = fmin(g_low, box.frame.origin.y);
        g_high = fmax(g_high, box.frame.origin.y);
        g_touched |= [hit([g_native convertPoint:NSMakePoint(40, 40) toView:nil]) isDescendantOf:g_native];
    });
}
// Which view AppKit would ask about files at a point: its own search, by a name that is not public. Only told, never judged.
static void say_drag_view(NSString *when, double x, double y) {
    if (![option(@"ask", @"0") isEqual:@"1"]) return;
    NSView *root = window().contentView.superview;
    SEL search = NSSelectorFromString(@"_hitTest:dragTypes:");
    if (![root respondsToSelector:search]) { printf("    %s: AppKit's search for a drag's view has another name now\n", when.UTF8String); return; }
    NSPoint p = at(x, y);
    p = [root convertPoint:p fromView:nil];
    NSView *found = ((NSView *(*)(id, SEL, NSPoint *, NSSet *))objc_msgSend)(root, search, &p, [NSSet setWithObject:NSPasteboardTypeFileURL]);
    printf("    %s: AppKit asks %s about files there\n", when.UTF8String, found ? NSStringFromClass(found.class).UTF8String : "no view");
}
static NSView *hit(NSPoint in_window) { return [window().contentView.superview hitTest:in_window]; }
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
    static bool quick;
    static __weak NSMenu *open;
    static NSRect before;
    [NSNotificationCenter.defaultCenter addObserverForName:NSMenuDidBeginTrackingNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
        NSMenu *m = n.object;
        if (!item(m, @"Copy login 2")) return;
        open = m;
        later(0.3, ^{
            NSRect click = [window() convertRectToScreen:NSMakeRect(at(60, native_frame().origin.y - 18.0).x, at(60, native_frame().origin.y - 18.0).y, 0, 0)];
            for (NSWindow *w in NSApp.windows) if (w.isVisible && [NSStringFromClass(w.class) containsString:@"Menu"])
                printf("    pop-up menu: %s from %.0f to %.0f, the click at %.0f (its second item belongs there)\n", NSStringFromClass(w.class).UTF8String, NSMinY(w.frame), NSMaxY(w.frame), click.origin.y);
            verdict(@"pop-up menu: a disabled item is disabled", !item(open, @"Not now").isEnabled);
            choose(item(open, @"Copy login 2"));
            [open cancelTracking];
        });
    }];
    step(^{
        NSArray *want = @[ @"Edit", @"Vault", @"Window", @"Help" ];
        NSArray *got = [NSApp.mainMenu.itemArray valueForKeyPath:@"submenu.title"];
        verdict(@"menu bar: the app's five menus, no others", got.count == 5 && [[got subarrayWithRange:NSMakeRange(1, 4)] isEqual:want]);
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
    static NSDatePicker *date;
    step(^{
        date = date_picker(window().contentView);
        NSSize size = date.bounds.size, own = date.fittingSize;
        printf("    date field: %.0f by %.0f, reads \"%s\"\n", size.width, size.height, date.accessibilityLabel.UTF8String ?: "");
        verdict(@"date field: shown in its own size, with its label and the app's day", date && !date.isHiddenOrHasHiddenAncestor
            && fabs(size.width - own.width) < 1.5 && fabs(size.height - own.height) < 1.5 && [date.accessibilityLabel isEqual:@"Date of birth"] && shows(date, 2031, 7, 8));
        pick(date, 2028, 2, 29);
    });
    step(^{
        verdict(@"date field: the app hears the day picked, and it stays", noted(@"picked 2028-2-29") && shows(date, 2028, 2, 29));
        pick(date, 1999, 1, 2);
    });
    step(^{
        verdict(@"date field: a day the app refuses goes back", noted(@"picked 1999-1-2") && shows(date, 2028, 2, 29));
        [window() makeFirstResponder:date];
    });
    step(^{
        verdict(@"date field: Blood hears that it has the keyboard", noted(@"native 8 true"));
        [window() selectNextKeyView:nil];
    });
    step(^{ verdict(@"date field: Tab at its end gives the keyboard back to Blood", window().firstResponder == canvas() && noted(@"native 8 false")); });
    static FakeDrag *picture;
    static uint64_t appkit_left;
    static NSTask *asked, *plain;
    step(^{
        verdict(@"status item: there, and an item of it reaches the app", noted(@"status"));
        picture = fake(100, 150);
        picture.draggingPasteboard = picture_board();
        verdict(@"memory: nothing of the pictures' mark before a picture came", probe_search() == 0);
        // What AppKit leaves behind when it alone reads the same picture twice, with no Blood in it.
        for (int i = 0; i < 2; i++) @autoreleasepool {
            for (NSPasteboardItem *it in picture.draggingPasteboard.pasteboardItems) (void)[it dataForType:NSPasteboardTypePNG].length;
        }
    });
    step(^{
        appkit_left = probe_search();
        (void)[(id)canvas() draggingEntered:picture];
    });
    step(^{
        verdict(@"a picture that is no file, over a view that takes it: the pointer may say so",
                [(id)canvas() draggingUpdated:picture] == NSDragOperationCopy && noted(@"picture over") && !noted(@"over"));
        verdict(@"dropped picture: taken", [(id)canvas() performDragOperation:picture]);
    });
    step(^{
        verdict(@"dropped picture: the app reads every byte", count_notes(picture_note()) == 1);
        verdict(@"import menu: the system's item is there", import_item(NSApp.mainMenu) != nil);
        [picture.draggingPasteboard releaseGlobally];
        picture = nil;
    });
    step(^{
        // 6 pieces are one whole copy. AppKit's own copies are not Blood's to wipe; more than one new one would be Blood's.
        uint64_t left = probe_search();
        printf("    pieces of the pictures' mark left: %llu by AppKit alone, %llu after Blood's drop\n", appkit_left, left);
        verdict(@"dropped picture: Blood leaves no more of it in memory than one read by AppKit does", left <= appkit_left + appkit_left / 2);
        NSData *bytes = marked();
        verdict(@"picture dragged to a folder: one file, named, every byte, nothing beside it", written_alone(bytes));
        ProbeGiver *giver = [[ProbeGiver alloc] init];
        giver.bytes = bytes;
        static ProbeGiver *kept;
        kept = giver;
        NSPasteboardItem *it = [[NSPasteboardItem alloc] init];
        [it setDataProvider:giver forTypes:@[ NSPasteboardTypePNG ]];
        asked = offer(@"Blood's provider", picture_provider(bytes), bytes);
        plain = offer(@"a plain item that gives when asked", it, bytes);
    });
    step(^{});
    step(^{});
    step(^{
        printf("    another program got: from Blood's provider %s, from a plain item %s\n", came(asked), came(plain));
        verdict(@"picture dragged to a program: another process gets every byte", asked && !asked.isRunning && asked.terminationStatus == 0);
    });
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
        say_drag_view(@"the page alone", 100, 150);
        // In, and let go before Blood had a turn.
        [g_notes removeAllObjects];
        NSDragOperation first = [(id)canvas() draggingEntered:fake(100, 150)];
        quick = first == NSDragOperationCopy && [(id)canvas() performDragOperation:fake(100, 150)];
    });
    step(^{});
    step(^{
        bool came = false;
        for (NSString *n in g_notes) came |= [n hasPrefix:@"dropped 2 /"];
        verdict(@"dropped files: taken too when let go at once", quick && came);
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
    });
    step(^{
        NSUInteger got = [g_notes indexOfObject:@"native 7 true"], lost = [g_notes indexOfObject:@"native 7 false"];
        verdict(@"native view: Blood hears that it took the keyboard, and gave it back", got != NSNotFound && lost != NSNotFound && got < lost);
        open_link(@"sysprobe://sheet");
        watch_fade();
    });
    step(^{});
    step(^{
        printf("    the sheet's native view while it came: %.2f to %.2f opaque, %.0f points of way\n", g_faint, g_full, g_high - g_low);
        verdict(@"sheet: its native view comes with it, fading and moving", g_faint < 0.9 && g_native.superview.alphaValue > 0.99 && g_high - g_low > 5);
        NSRect f = native_frame();
        say_drag_view(@"under a sheet", 300, 500);
        (void)[(id)overlay_view() draggingEntered:fake(300, 500)];
        NSView *ov = overlay_view(), *there = hit([g_native convertPoint:NSMakePoint(40, 40) toView:nil]);
        printf("    native view at %.0f %.0f, %.0f by %.0f; page %ld, overlay %ld, native view %ld of %lu\n", f.origin.x, f.origin.y, f.size.width, f.size.height,
            (long)layer_of(canvas()), (long)layer_of(ov), (long)layer_of(g_native), (unsigned long)window().contentView.subviews.count);
        verdict(@"sheet: its native view is shown, 120 points high", !g_native.isHiddenOrHasHiddenAncestor && fabs(f.size.height - 120) < 1);
        // The date field stays in the page, so Blood's overlay has a layer of its own.
        verdict(@"sheet: the page's native view lies under Blood's overlay, the sheet's own above it", ov && layer_of(ov) > layer_of(canvas()) + 1 && layer_of(g_native) > layer_of(ov));
        verdict(@"sheet: a click on the native view reaches it, one beside it Blood", there && [there isDescendantOf:g_native] && ov && hit(at(300, 500)) == ov);
        [window() makeFirstResponder:g_native];
        g_native.string = @"";
        key(@"z", 6, 0);
    });
    step(^{});
    step(^{
        verdict(@"sheet: the native view gets what is typed", [g_native.string isEqual:@"z"]);
        verdict(@"sheet: its layer hands files on, and where no view takes them they are refused",
                [overlay_view().registeredDraggedTypes containsObject:NSPasteboardTypeFileURL] && [(id)overlay_view() draggingUpdated:fake(300, 500)] == NSDragOperationNone);
        [(id)overlay_view() draggingExited:fake(300, 500)];
        verdict(@"sheet: files thrown at it are refused before Blood has answered", [(id)overlay_view() draggingEntered:fake(300, 500)] == NSDragOperationNone);
        [(id)overlay_view() draggingExited:fake(300, 500)];
        [window() makeFirstResponder:g_native];
        open_link(@"sysprobe://gone");
        watch_fade();
    });
    step(^{});
    step(^{
        printf("    the sheet's native view while it went: %.2f to %.2f opaque\n", g_faint, g_full);
        verdict(@"sheet: its native view goes with it, fading, out of the reach of keys and clicks", g_full > g_faint && g_faint < 0.9 && g_native.isHiddenOrHasHiddenAncestor
            && window().firstResponder == canvas() && !g_touched);
        open_link(@"sysprobe://page");
    });
    step(^{});
    step(^{
        verdict(@"sheet: closed, the native view is back in the page and the overlay's layer is gone", !g_native.isHiddenOrHasHiddenAncestor && fabs(native_frame().size.height - 90) < 1 && !overlay_view());
        open_link(@"sysprobe://ask");
    });
    static NSUInteger rows;
    for (int i = 0; i < 2; i++) step(^{});
    step(^{
        NSArray<NSView *> *b = alert_parts(NSButton.class);
        NSTextField *f = (NSTextField *)alert_parts(NSTextField.class).firstObject;
        NSRect r = window().attachedSheet.frame;
        printf("    alert: %.0f by %.0f, buttons", r.size.width, r.size.height);
        for (NSView *v in b) { NSRect q = [v convertRect:v.bounds toView:nil]; printf(" \"%s\" at %.0f %.0f, %.0f by %.0f;", ((NSButton *)v).title.UTF8String, q.origin.x, q.origin.y, q.size.width, q.size.height); }
        printf(" field %.0f by %.0f\n", f.bounds.size.width, f.bounds.size.height);
        verdict(@"alert: the system's, on the window, Cancel at the left, Delete not to be pressed yet", b.count == 2 && [((NSButton *)b[0]).title isEqual:@"Cancel"]
            && alert_button(@"Cancel").isEnabled && alert_button(@"Delete") && !alert_button(@"Delete").isEnabled && f);
        rows = count_notes(@"menu row=2");
        double y = native_frame().origin.y - 18.0;
        mouse(NSEventTypeRightMouseDown, 60, y);
        mouse(NSEventTypeRightMouseUp, 60, y);
        if (f && !f.currentEditor) [f.window makeFirstResponder:f];
        [(NSTextView *)f.currentEditor insertText:@"DELETE" replacementRange:NSMakeRange(NSNotFound, 0)];
    });
    step(^{});
    step(^{
        verdict(@"alert: a click on the page behind it does nothing", count_notes(@"menu row=2") == rows);
        verdict(@"alert: the app hears what is typed, and lets Delete be pressed", noted(@"alert text DELETE") && alert_button(@"Delete").isEnabled);
        [alert_button(@"Delete") performClick:nil];
    });
    for (int i = 0; i < 2; i++) step(^{});
    step(^{
        verdict(@"alert: its answer comes once, and it does not come back", count_notes(@"alert deleted") == 1 && !window().attachedSheet);
        open_link(@"sysprobe://error");
    });
    for (int i = 0; i < 2; i++) step(^{});
    step(^{
        NSWindow *a = window().attachedSheet;
        if (!a) return;
        NSEvent *e = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime
                                  windowNumber:a.windowNumber context:nil characters:@"\r" charactersIgnoringModifiers:@"\r" isARepeat:NO keyCode:36];
        // Nor has its button Return as its key then, in a plain AppKit alert either: it is pressed by hand.
        printf("    the alert has the keyboard: %d%s\n", a.isKeyWindow, a.isKeyWindow ? "" : ", so Return is NOT tried, only its button");
        if (a.isKeyWindow) [NSApp postEvent:e atStart:NO];
        else [alert_button(@"OK") performClick:nil];
    });
    for (int i = 0; i < 2; i++) step(^{});
    step(^{
        verdict(@"alert: Return, or a press where it has no keyboard, answers it with its only button", count_notes(@"alert fine") == 1 && !window().attachedSheet);
        open_link(@"sysprobe://ask");
    });
    for (int i = 0; i < 2; i++) step(^{});
    static bool stood;
    step(^{ stood = window().attachedSheet != nil; open_link(@"sysprobe://page"); });
    for (int i = 0; i < 2; i++) step(^{});
    step(^{
        verdict(@"alert: the app takes one down, and hears no answer", stood && !window().attachedSheet && !noted(@"alert kept") && count_notes(@"alert deleted") == 1);
        open_link(@"sysprobe://code");
        g_faces = [NSMutableSet set];
    });
    for (int i = 0; i < 4; i++) step(^{});
    for (int i = 0; i < 9; i++) step(^{ watch_countdown(); });
    step(^{
        double mb = gt_memory().graphics;
        printf("    countdown: ring off by %.4f of a turn at most, %lu numbers seen in 3 s, %.1f MB of graphics memory\n", g_ring_off, (unsigned long)g_faces.count, mb);
        verdict(@"countdown: macOS runs it, not Blood", countdown_view() != nil);
        verdict(@"countdown: the ring is where the clock is", countdown_view() && g_ring_off < 0.01);
        verdict(@"countdown: its number changes each second", g_faces.count >= 3 && g_faces.count <= 5);
        verdict(@"countdown: ticks each second keep no drawing memory", mb < 40);
        open_link(@"sysprobe://page");
    });
    step(^{});
    step(^{
        verdict(@"countdown: gone with the page's own", !countdown_view());
        // Into the field "Name".
        for (int k = 3; k <= 5; k++) blood_ui_post_event(g_host, k, 0, 100 * 16, 247 * 16);
        key(@"a", 0, 0);
    });
    for (int i = 0; i < 3; i++) step(^{});
    step(^{
        NSView *box = caret_box();
        NSTextInsertionIndicator *c = (NSTextInsertionIndicator *)box.subviews.firstObject;
        before = box ? box.frame : NSZeroRect;
        printf("    caret: %s at %.1f %.1f, %.1f by %.1f, mode %ld, window key %d, %.1f MB of graphics memory\n", box ? NSStringFromClass(c.class).UTF8String : "none", before.origin.x, before.origin.y,
            before.size.width, before.size.height, box ? (long)c.displayMode : -1L, window().isKeyWindow, gt_memory().graphics);
        verdict(@"caret: at rest it is the system's", box && [c isKindOfClass:[NSTextInsertionIndicator class]]);
        key(@"b", 11, 0);
    });
    step(^{
        verdict(@"caret: Blood's while letters come", !caret_box());
    });
    for (int i = 0; i < 2; i++) step(^{});
    step(^{
        verdict(@"caret: the system's again, further on", caret_box() && caret_box().frame.origin.x > before.origin.x + 2);
        // Points of Blood's page: the chip at the right, then the box above it.
        blood_ui_post_event(g_host, 3, 0, 820 * 16, 205 * 16);
        blood_ui_post_event(g_host, 4, 0, 820 * 16, 205 * 16);
    });
    step(^{ blood_ui_post_event(g_host, 3, 0, 300 * 16, 150 * 16); });
    step(^{ blood_ui_post_event(g_host, 5, 0, 300 * 16, 150 * 16); });
    step(^{
        verdict(@"carried inside the window: over the box, dropped there, then ended", noted(@"chip over") && noted(@"chip put")
            && [g_notes indexOfObject:@"chip put"] < [g_notes indexOfObject:@"chip ended"]);
        verdict(@"idle time: known", noted(@"idle known=true"));
        [g_notes removeAllObjects];
        mouse(NSEventTypeLeftMouseDown, 820, 205);
    });
    // The keys go to another program right after the press, as macOS says it: the pull goes on.
    step(^{ [window().delegate windowDidResignKey:[NSNotification notificationWithName:NSWindowDidResignKeyNotification object:window()]]; });
    step(^{ mouse(NSEventTypeLeftMouseDragged, 300, 150); });
    step(^{ mouse(NSEventTypeLeftMouseUp, 300, 150); });
    step(^{
        verdict(@"carried on when the window loses the keys in between", noted(@"chip over") && noted(@"chip put"));
        verdict(@"menu bar: the system knows the Help menu", NSApp.helpMenu != nil && NSApp.helpMenu == NSApp.mainMenu.itemArray.lastObject.submenu);
        key(@"?", 44, NSEventModifierFlagCommand | NSEventModifierFlagShift);
    });
    step(^{});
    step(^{
        NSWindow *h = titled(@"Probe Help");
        NSSize size = [h contentRectForFrameRect:h.frame].size;
        verdict(@"second window: Cmd+? opens it, 640 by 760", h && size.width == 640 && size.height == 760);
        verdict(@"second window: its smallest size is 480 by 520", h && h.contentMinSize.width == 480 && h.contentMinSize.height == 520);
        verdict(@"second window: the first is still there", window().isVisible);
        [h setFrame:NSMakeRect(120, 140, 600, 620) display:YES];
    });
    step(^{ [titled(@"Probe Help") performClose:nil]; });
    step(^{});
    step(^{
        verdict(@"second window: closes alone, and the app hears it", noted(@"help closed") && !titled(@"Probe Help") && window().isVisible && !noted(@"main closed"));
        choose(item(NSApp.mainMenu, @"Probe Help"));
    });
    step(^{});
    step(^{
        verdict(@"second window: comes back where it was left", NSEqualRects(titled(@"Probe Help").frame, NSMakeRect(120, 140, 600, 620)));
        [titled(@"Probe Help") performClose:nil];
        [window() performClose:nil];
    });
    step(^{});
    step(^{
        verdict(@"no window: the app stays", noted(@"main closed") && !titled(@"System probe"));
        (void)[NSApp.delegate applicationShouldHandleReopen:NSApp hasVisibleWindows:NO];
    });
    step(^{});
    step(^{
        verdict(@"no window: a click on the Dock icon opens it again", noted(@"reopen visible=false") && titled(@"System probe"));
        [titled(@"System probe") performClose:nil];
    });
    step(^{});
    step(^{
        g_last_step = true;
        [NSApp terminate:nil];
        later(3.0, ^{ finish(false); });
    });
}

// ---- resize: does a frame of the new size come with the window's? ----

static NSUInteger g_sizes, g_at_once;
static double g_waits, g_since; // the longest wait; since when a size waits, 0 for none
static CGSize g_drawn;
static bool drawn_fits(void) {
    NSSize s = canvas().bounds.size;
    double k = window().backingScaleFactor;
    return fabs(g_drawn.width - s.width * k) < 1.5 && fabs(g_drawn.height - s.height * k) < 1.5;
}
static void watch_sizes(void) {
    SEL next = @selector(nextDrawable), size = @selector(setFrameSize:);
    CALayer *layer = canvas().layer;
    gt_wrap(layer.class, next, ^id(IMP was) { return ^GtRaw(id me) {
        GtRaw got = ((GtRaw (*)(id, SEL))was)(me, next);
        if (me != layer || !got) return got;
        id<MTLTexture> t = ((__bridge id<CAMetalDrawable>)got).texture;
        g_drawn = CGSizeMake(t.width, t.height);
        if (g_since > 0 && drawn_fits()) { g_waits = fmax(g_waits, CACurrentMediaTime() - g_since); g_since = 0; }
        return got; }; });
    Method m = class_getInstanceMethod(canvas().class, size);
    void (*was)(id, SEL, NSSize) = (void (*)(id, SEL, NSSize))method_getImplementation(m);
    method_setImplementation(m, imp_implementationWithBlock(^(NSView *me, NSSize to) {
        const bool other = me == canvas() && !NSEqualSizes(me.frame.size, to);
        if (other && g_since == 0) g_since = CACurrentMediaTime();
        was(me, size, to);
        if (!other) return;
        g_sizes++;
        if (g_since == 0) g_at_once++;
    }));
}
static void resized(NSString *what) {
    NSSize s = canvas().bounds.size;
    printf("    %s: %lu sizes, %lu drawn before AppKit went on, longest wait %.1f ms; now %.0f by %.0f\n", what.UTF8String, (unsigned long)g_sizes, (unsigned long)g_at_once,
        g_since > 0 ? 1e3 * (CACurrentMediaTime() - g_since) : 1e3 * g_waits, s.width, s.height);
    verdict([what stringByAppendingString:@": each size is drawn before the window shows it"], g_sizes > 0 && g_at_once == g_sizes);
    verdict([what stringByAppendingString:@": the native view is where the page has it"], !g_native.isHiddenOrHasHiddenAncestor && fabs(native_frame().size.width - (s.width - 40)) < 2);
    g_sizes = g_at_once = 0;
    g_waits = g_since = 0;
}
static void plan_resize(void) {
    watch_sizes();
    printf("    less motion: %d\n", NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion);
    later(0.5, ^{ [window() zoom:nil]; });
    later(2.0, ^{ resized(@"zoomed"); [window() zoom:nil]; });
    later(3.5, ^{ resized(@"zoomed back"); [window() toggleFullScreen:nil]; });
    later(7.0, ^{ verdict(@"full screen: on", (window().styleMask & NSWindowStyleMaskFullScreen) != 0); resized(@"into full screen"); [window() toggleFullScreen:nil]; });
    later(10.5, ^{
        verdict(@"full screen: off", (window().styleMask & NSWindowStyleMaskFullScreen) == 0);
        resized(@"out of full screen");
        printf("%d ok, %d failed\n", g_good, g_bad);
        fflush(stdout);
        exit(g_bad ? 1 : 0);
    });
}

// ---- window, for memory.sh ----

static void change_layers(void) {
    CAMetalLayer *layer = (CAMetalLayer *)canvas().layer;
    NSArray<NSString *> *wh = [option(@"size", @"700x560") componentsSeparatedByString:@"x"];
    [window() setContentSize:NSMakeSize(wh[0].doubleValue, wh[1].doubleValue)];
    if ([option(@"drawables", @"3") isEqual:@"2"]) layer.maximumDrawableCount = 2;
    if ([option(@"opaque", @"0") isEqual:@"1"]) layer.opaque = YES;
    // Everything Blood puts behind its canvas: the sidebar's vibrancy view and the opaque backing.
    if ([option(@"backdrop", @"1") isEqual:@"0"])
        for (NSView *v in [window().contentView.subviews copy]) if (v != canvas()) [v removeFromSuperview];
}

void probe_start(uint64_t host) {
    @autoreleasepool {
        g_host = host;
        g_steps = [NSMutableArray array];
        g_native = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 0, 100, 90)];
        g_native.string = @"A native text view in a slot of Blood's page. Type here, in Japanese too.";
        if (probe_mode() != 2) verdict(@"native view: attached", blood_mac_surface_attach(host, 7, (__bridge void *)g_native) == 1);
        if (probe_mode() == 1) { plan_check(); later(1.0, ^{ go(); }); }
        if (probe_mode() == 2) change_layers();
        if (probe_mode() == 4) later(1.0, ^{ plan_resize(); });
    }
}
