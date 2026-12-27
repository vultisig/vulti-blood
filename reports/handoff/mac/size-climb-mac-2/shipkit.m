// parkit.dylib : inside a program of mine only (the Blood scratch copy, the Swift test build). Reads commands from the pipe PARKIT, answers on PARKIT.out.
// It works that program's OWN windows: size, look, keys, mouse, accessibility tree, a picture of one own window. The program is told that it is active and
// that its front window has the keyboard, so nothing is taken from whoever works at this Mac. The general clipboard is never used here.
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include <objc/runtime.h>
#include <objc/message.h>
#include <dlfcn.h>
#include <time.h>
#import <Metal/Metal.h>
static FILE *out; static NSPoint g_mouse; static BOOL g_mouse_on; static NSUInteger g_down;
static NSWindow *mainW(void) { NSWindow *b = nil; for (NSWindow *w in NSApp.windows) if (w.isVisible && !w.sheetParent && w.frame.size.height > 400 && (!b || w.frame.size.width * w.frame.size.height > b.frame.size.width * b.frame.size.height)) b = w; return b; }
static NSWindow *front(void) { NSWindow *w = mainW(); while (w.attachedSheet) w = w.attachedSheet; return w; }
static id get(id o, NSString *n) { if (![o respondsToSelector:NSSelectorFromString(n)]) return nil; @try { return [o valueForKey:n]; } @catch (NSException *x) { return nil; } }
static NSString *text(id o) { NSMutableArray *a = [NSMutableArray array]; for (NSString *k in @[@"accessibilityLabel", @"accessibilityTitle", @"accessibilityPlaceholderValue", @"accessibilityValue"]) { id v = get(o, k); if (!v || v == NSNull.null) continue; NSString *s = [NSString stringWithFormat:@"%@", v]; if (s.length && ![a containsObject:s]) [a addObject:s]; } return [a componentsJoinedByString:@" / "]; }
static void walk(id o, int d, void (^b)(id, int, BOOL *), BOOL *stop) { if (d > 60 || *stop) return; b(o, d, stop); for (id c in (NSArray *)get(o, @"accessibilityChildren") ?: @[]) { if (*stop) return; walk(c, d + 1, b, stop); } }
static NSRect place(id e, NSWindow *w) { NSValue *v = get(e, @"accessibilityFrame"); NSRect f = v ? v.rectValue : NSZeroRect, o = w.frame; return NSMakeRect(f.origin.x - o.origin.x, NSMaxY(o) - NSMaxY(f), f.size.width, f.size.height); }
static NSString *role(id e) { return get(e, @"accessibilityRole") ?: @"?"; }
static BOOL enabled(id e) { id v = [e respondsToSelector:@selector(isAccessibilityEnabled)] ? @([e isAccessibilityEnabled]) : nil; return v ? [v boolValue] : YES; }
// "TEXT" or "TEXT~n" (the n-th, from 0) or "TEXT~n~ROLE"
static id find(NSString *q) { NSArray *p = [q componentsSeparatedByString:@"~"]; NSString *t = p[0]; BOOL only = [t hasPrefix:@"="]; if (only) t = [t substringFromIndex:1]; NSString *r = p.count > 2 ? p[2] : nil; int n = p.count > 1 ? [p[1] intValue] : 0; __block id ex = nil, bt = nil, any = nil; __block int a = 0, b = 0, c = 0; BOOL s = NO; NSWindow *w = front();
    walk(w, 0, ^(id e, int d, BOOL *stop) { (void)d; (void)stop; NSString *x = text(e), *ro = role(e); if (r && ![ro containsString:r]) return; if ([x rangeOfString:t options:NSCaseInsensitiveSearch].location == NSNotFound) return; if (place(e, w).size.width < 1) return;
        BOOL bu = [ro containsString:@"Button"] || [ro containsString:@"TextField"] || [ro containsString:@"CheckBox"] || [ro containsString:@"MenuItem"]; NSString *first = [x componentsSeparatedByString:@" / "][0];
        if ((bu || r) && ([x isEqual:t] || [first isEqual:t])) { if (a++ == n) ex = e; } if (bu) { if (b++ == n) bt = e; } if (c++ == n) any = e; }, &s); return only ? ex : ex ?: bt ?: any; }
static void mouse(NSEventType t, NSPoint tl, int clicks, NSEventModifierFlags m) { NSWindow *w = front(); NSPoint p = NSMakePoint(tl.x, w.frame.size.height - tl.y); g_mouse = [w convertPointToScreen:p]; g_mouse_on = YES;
    if (t == NSEventTypeLeftMouseDown) g_down = 1; if (t == NSEventTypeLeftMouseUp) g_down = 0;
    [NSApp postEvent:[NSEvent mouseEventWithType:t location:p modifierFlags:m timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:w.windowNumber context:nil eventNumber:0 clickCount:clicks pressure:t == NSEventTypeLeftMouseDown ? 1 : 0] atStart:NO]; }
static NSEventModifierFlags mods(NSString *s) { NSEventModifierFlags f = 0; if ([s containsString:@"c"]) f |= NSEventModifierFlagCommand; if ([s containsString:@"s"]) f |= NSEventModifierFlagShift; if ([s containsString:@"o"]) f |= NSEventModifierFlagOption; return f; }
static void key(unsigned short k, NSString *c, NSEventModifierFlags m) { for (int i = 0; i < 2; i++) [NSApp postEvent:[NSEvent keyEventWithType:i ? NSEventTypeKeyUp : NSEventTypeKeyDown location:NSZeroPoint modifierFlags:m timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:front().windowNumber context:nil characters:c charactersIgnoringModifiers:c isARepeat:NO keyCode:k] atStart:NO]; }
static BOOL spot(NSString *q, NSPoint *p) { NSArray *a = [q componentsSeparatedByString:@","]; if (a.count == 2 && [a[0] doubleValue] + [a[1] doubleValue] > 0 && [q rangeOfCharacterFromSet:NSCharacterSet.letterCharacterSet].location == NSNotFound) { *p = NSMakePoint([a[0] doubleValue], [a[1] doubleValue]); return YES; } id e = find(q); if (!e) return NO; NSRect r = place(e, front()); *p = NSMakePoint(NSMidX(r), NSMidY(r)); return YES; }
@interface DKDrag : NSObject <NSDraggingInfo>
@property NSPoint draggingLocation; @property(strong) NSPasteboard *draggingPasteboard; @property NSDraggingFormation draggingFormation; @property BOOL animatesToDestination; @property NSInteger numberOfValidItemsForDrop;
@end
@implementation DKDrag
- (NSWindow*)draggingDestinationWindow{return front();}
- (NSDragOperation)draggingSourceOperationMask{return NSDragOperationCopy;}
- (NSPoint)draggedImageLocation{return self.draggingLocation;}
- (NSImage*)draggedImage{return nil;}
- (id)draggingSource{return nil;}
- (NSInteger)draggingSequenceNumber{return 1;}
- (void)slideDraggedImageTo:(NSPoint)p{(void)p;}
- (NSArray<NSString*>*)namesOfPromisedFilesDroppedAtDestination:(NSURL*)u{(void)u;return nil;}
- (void)enumerateDraggingItemsWithOptions:(NSDraggingItemEnumerationOptions)o forView:(NSView*)v classes:(NSArray<Class>*)c searchOptions:(NSDictionary*)s usingBlock:(void(^)(NSDraggingItem*,NSInteger,BOOL*))b{(void)o;(void)v;(void)c;(void)s;(void)b;}
- (NSSpringLoadingHighlight)springLoadingHighlight{return NSSpringLoadingHighlightNone;}
- (void)resetSpringLoading{}
@end
static NSMenu *g_menu;
typedef CGImageRef (*Shot)(CGRect, uint32_t, uint32_t, uint32_t);
static NSString *picture(NSWindow *w, NSString *path) { Shot f = (Shot)dlsym(RTLD_DEFAULT, "CGWindowListCreateImage"); if (!f) return @"no way to picture"; CGImageRef i = f(CGRectNull, 1 << 3, (uint32_t)w.windowNumber, 1 | (1 << 3)); if (!i) return @"no picture"; NSBitmapImageRep *r = [[NSBitmapImageRep alloc] initWithCGImage:i]; NSString *s = [NSString stringWithFormat:@"%zux%zu of %.0fx%.0f", CGImageGetWidth(i), CGImageGetHeight(i), w.frame.size.width, w.frame.size.height]; CGImageRelease(i); [[r representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:path atomically:YES]; return s; }
static NSScrollView *scroller(NSView *v) { NSScrollView *b = [v isKindOfClass:NSScrollView.class] ? (NSScrollView *)v : nil; for (NSView *c in v.subviews) { NSScrollView *x = scroller(c); if (x && (!b || x.frame.size.width * x.frame.size.height > b.frame.size.width * b.frame.size.height)) b = x; } return b; }
static NSString *run(NSArray<NSString *> *a) {
    NSString *c = a[0], *x = a.count > 1 ? a[1] : @""; NSPoint p; NSWindow *w = front(), *m = mainW();
    if ([c isEqual:@"size"]) { NSRect f = m.frame; double top = NSMaxY(f), W = [x doubleValue], H = [a[2] doubleValue]; f.size = NSMakeSize(W, H); f.origin.y = top - H; [m setFrame:f display:YES]; return [NSString stringWithFormat:@"%.0fx%.0f content %.0fx%.0f", m.frame.size.width, m.frame.size.height, m.contentLayoutRect.size.width, m.contentLayoutRect.size.height]; }
    if ([c isEqual:@"at"]) { NSRect f = m.frame; NSRect s = NSScreen.screens[0].frame; [m setFrameOrigin:NSMakePoint([x doubleValue], NSMaxY(s) - [a[2] doubleValue] - f.size.height)]; return @"moved"; }
    if ([c isEqual:@"look"]) { NSApp.appearance = [NSAppearance appearanceNamed:[x isEqual:@"dark"] ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua]; return x; }
    if ([c isEqual:@"windows"]) { NSMutableString *s = [NSMutableString string]; for (NSWindow *v in NSApp.windows) if (v.isVisible) { NSRect f = v.frame; [s appendFormat:@"\n  %@ #%ld %.0fx%.0f at %.0f,%.0f sheet %d \"%@\" level %ld look %@", NSStringFromClass(v.class), (long)v.windowNumber, f.size.width, f.size.height, f.origin.x, f.origin.y, v.sheetParent != nil, v.title, (long)v.level, v.effectiveAppearance.name]; } return s; }
    if ([c isEqual:@"shot"]) return picture(w, x);
    if ([c isEqual:@"shotmain"]) return picture(m, x);
    if ([c isEqual:@"shotmenu"]) { for (NSWindow *v in NSApp.windows) if (v.isVisible && ![NSStringFromClass(v.class) containsString:@"StatusBar"] && v != m && !v.sheetParent && ([NSStringFromClass(v.class) containsString:@"Menu"] || v.level > 20)) return [NSStringFromClass(v.class) stringByAppendingFormat:@" at %.1f,%.1f %@", v.frame.origin.x - m.frame.origin.x, NSMaxY(m.frame) - NSMaxY(v.frame), picture(v, x)]; return @"no menu window"; }
    if ([c isEqual:@"frames"]) { NSMutableString *s = [NSMutableString stringWithString:@"depth\trole\tsubrole\ttext\tx\ty\tw\th\n"]; __block int n = 0; BOOL st = NO; walk(w, 0, ^(id e, int d, BOOL *stop) { if (++n > 4000) { *stop = YES; return; } NSRect r = place(e, w); NSString *t = [[text(e) stringByReplacingOccurrencesOfString:@"\n" withString:@" "] stringByReplacingOccurrencesOfString:@"\t" withString:@" "]; if (t.length > 300) t = [t substringToIndex:300]; [s appendFormat:@"%d\t%@\t%@\t%@\t%.1f\t%.1f\t%.1f\t%.1f\n", d, role(e), get(e, @"accessibilitySubrole") ?: @"", t, r.origin.x, r.origin.y, r.size.width, r.size.height]; }, &st); [s writeToFile:x atomically:YES encoding:NSUTF8StringEncoding error:nil]; return [NSString stringWithFormat:@"%d elements", n]; }
    if ([c isEqual:@"has"]) { id e = find(x); return e ? [NSString stringWithFormat:@"yes %@ \"%@\"%@", role(e), [text(e) substringToIndex:MIN(60, text(e).length)], enabled(e) ? @"" : @" disabled"] : @"NO"; }
    if ([c isEqual:@"press"]) { id e = find(x); if (!e) return @"NOT FOUND"; if (!enabled(e)) return @"DISABLED"; return [e accessibilityPerformPress] ? @"pressed" : @"press said no"; }
    if ([c isEqual:@"showmenu"]) { id e = find(x); if (!e) return @"NOT FOUND"; return [e accessibilityPerformShowMenu] ? @"shown" : @"said no"; }
    if ([c isEqual:@"setfocus"]) { id e = find(x); if (!e) return @"NOT FOUND"; [e setAccessibilityFocused:YES]; return @"asked"; }
    if ([c isEqual:@"click"]) { if (!spot(x, &p)) return @"NOT FOUND"; mouse(NSEventTypeMouseMoved, p, 0, 0); mouse(NSEventTypeLeftMouseDown, p, 1, 0); mouse(NSEventTypeLeftMouseUp, p, 1, 0); return [NSString stringWithFormat:@"at %.1f,%.1f", p.x, p.y]; }
    if ([c isEqual:@"rclick"]) { if (!spot(x, &p)) return @"NOT FOUND"; mouse(NSEventTypeRightMouseDown, p, 1, 0); mouse(NSEventTypeRightMouseUp, p, 1, 0); return @"ok"; }
    if ([c isEqual:@"down"]) { if (!spot(x, &p)) return @"NOT FOUND"; mouse(NSEventTypeMouseMoved, p, 0, 0); mouse(NSEventTypeLeftMouseDown, p, 1, 0); return [NSString stringWithFormat:@"at %.1f,%.1f", p.x, p.y]; }
    if ([c isEqual:@"up"]) { if (!spot(x, &p)) return @"NOT FOUND"; mouse(NSEventTypeLeftMouseUp, p, 1, 0); return @"ok"; }
    if ([c isEqual:@"hover"]) { if (!spot(x, &p)) return @"NOT FOUND"; mouse(NSEventTypeMouseMoved, NSMakePoint(p.x - 2, p.y), 0, 0); mouse(NSEventTypeMouseMoved, p, 0, 0); return [NSString stringWithFormat:@"at %.1f,%.1f", p.x, p.y]; }
    if ([c isEqual:@"wheel"]) { if (!spot(x, &p)) return @"NOT FOUND"; NSScrollView *sv = scroller(w.contentView); if (sv && [sv.documentView isKindOfClass:NSView.class] && a.count > 3) { double maxY = MAX(0, sv.documentView.frame.size.height - sv.contentView.bounds.size.height), t = [a[3] doubleValue]; NSEdgeInsets in = sv.contentInsets; [sv.contentView scrollToPoint:NSMakePoint(0, t <= 0 ? -in.top : t >= 1 ? maxY + in.bottom : maxY * t)]; [sv reflectScrolledClipView:sv.contentView]; return @"scrolled"; }
        CGEventRef e = CGEventCreateScrollWheelEvent2(NULL, kCGScrollEventUnitPixel, 1, (int32_t)[a[2] intValue], 0, 0); NSPoint sp = [w convertPointToScreen:NSMakePoint(p.x, w.frame.size.height - p.y)]; CGEventSetLocation(e, CGPointMake(sp.x, NSMaxY(NSScreen.screens[0].frame) - sp.y)); CGEventSetIntegerValueField(e, kCGScrollWheelEventIsContinuous, 1); CGEventSetIntegerValueField(e, 51, w.windowNumber); CGEventSetIntegerValueField(e, 91, w.windowNumber); CGEventSetIntegerValueField(e, 92, w.windowNumber); g_mouse = sp; g_mouse_on = YES;
        { void (*loc)(CGEventRef, CGPoint) = dlsym(RTLD_DEFAULT, "CGEventSetWindowLocation"); if (loc) loc(e, CGPointMake(p.x, p.y)); } CGEventPostToPid(getpid(), e); CFRelease(e); return @"sent"; }
    if ([c isEqual:@"insert"]) { id r = front().firstResponder; if (![r isKindOfClass:NSTextView.class]) return @"no text has the focus"; for (NSUInteger i = 0; i < x.length; i++) [r insertText:[x substringWithRange:NSMakeRange(i, 1)] replacementRange:NSMakeRange(NSNotFound, 0)]; return @"inserted"; }
    if ([c isEqual:@"type"]) { x = [x stringByReplacingOccurrencesOfString:@"\\n" withString:@"\r"]; for (NSUInteger i = 0; i < x.length; i++) { NSString *q = [x substringWithRange:NSMakeRange(i, 1)]; key([q isEqual:@"\r"] ? 36 : 0, q, 0); } return [NSString stringWithFormat:@"%lu keys", (unsigned long)x.length]; }
    if ([c isEqual:@"key"]) { int k = [x intValue]; NSString *u = a.count > 3 ? a[3] : k == 36 ? @"\r" : k == 49 ? @" " : k == 51 ? @"\x7f" : k == 53 ? @"\x1b" : k == 48 ? @"\t" : k == 0 ? @"a" : k == 125 ? @"\uF701" : k == 126 ? @"\uF700" : k == 119 ? @"\uF72B" : k == 115 ? @"\uF729" : @""; key((unsigned short)k, u, a.count > 2 ? mods(a[2]) : 0); return @"ok"; }
    if ([c isEqual:@"menuitems"]) { NSMutableString *s = [NSMutableString string]; for (NSMenuItem *i in g_menu.itemArray) [s appendFormat:@"[%@%@%@%@%@]", i.isSeparatorItem ? @"---" : i.title, i.state ? @" on" : @"", i.hasSubmenu ? @" >" : @"", i.image ? @" icon" : @"", i.isEnabled ? @"" : @" off"]; return s; }
    if ([c isEqual:@"menupick"]) { NSMenu *n = g_menu; NSInteger k = -1; for (NSInteger i = 0; i < n.numberOfItems; i++) if ([[n itemAtIndex:i].title hasPrefix:x]) { k = i; break; } [n cancelTrackingWithoutAnimation]; if (k < 0) return @"NOT IN THE MENU"; dispatch_after(dispatch_time(0, 2e8), dispatch_get_main_queue(), ^{ [n performActionForItemAtIndex:k]; }); return @"picked"; }
    if ([c isEqual:@"menuclose"]) { [g_menu cancelTrackingWithoutAnimation]; return @"closed"; }
    if ([c isEqual:@"drop"]) { NSView *root = w.contentView.superview; NSPoint q = NSMakePoint([x doubleValue], w.frame.size.height - [a[2] doubleValue]), h = [root convertPoint:q fromView:nil]; NSView *f = ((NSView *(*)(id, SEL, NSPoint *, NSSet *))objc_msgSend)(root, NSSelectorFromString(@"_hitTest:dragTypes:"), &h, [NSSet setWithObject:NSPasteboardTypeFileURL]); if (!f) return @"refused"; NSPasteboard *b = [NSPasteboard pasteboardWithUniqueName]; [b clearContents]; [b writeObjects:@[[NSURL fileURLWithPath:a[3]]]]; DKDrag *d = [DKDrag new]; d.draggingLocation = q; d.draggingPasteboard = b; [(id)f draggingEntered:d]; for (int i = 1; i < 8; i++) dispatch_after(dispatch_time(0, i * 5e7), dispatch_get_main_queue(), ^{ [(id)f draggingUpdated:d]; }); dispatch_after(dispatch_time(0, 5e8), dispatch_get_main_queue(), ^{ [(id)f performDragOperation:d]; }); return NSStringFromClass(f.class); }
    if ([c isEqual:@"files"]) { NSMutableArray *u = [NSMutableArray array]; for (NSUInteger i = 1; i < a.count; i++) [u addObject:[NSURL fileURLWithPath:a[i]]]; [NSApp.delegate application:NSApp openURLs:u]; return @"given"; }
    if ([c isEqual:@"focus"]) { NSMutableString *s = [NSMutableString stringWithFormat:@"first responder %@", NSStringFromClass(w.firstResponder.class)]; BOOL st = NO; walk(w, 0, ^(id e, int d, BOOL *stop) { (void)d; (void)stop; if ([e respondsToSelector:@selector(isAccessibilityFocused)] && [e isAccessibilityFocused]) [s appendFormat:@"; %@ \"%@\"", role(e), [text(e) substringToIndex:MIN(40, text(e).length)]]; }, &st); return s; }
    if ([c isEqual:@"quit"]) { dispatch_after(dispatch_time(0, 1e8), dispatch_get_main_queue(), ^{ [NSApp terminate:nil]; }); return @"asked"; }
    return @"unknown"; }
static void swap(Class c, SEL s, BOOL cls, id blk) { Method m = cls ? class_getClassMethod(c, s) : class_getInstanceMethod(c, s); if (m) method_setImplementation(m, imp_implementationWithBlock(blk)); }
__attribute__((constructor)) static void start(void) {
    const char *q = getenv("PARKIT"); if (!q) return; NSString *path = @(q); unsetenv("DYLD_INSERT_LIBRARIES"); unsetenv("PARKIT");
    out = fopen([path stringByAppendingString:@".out"].UTF8String, "w"); if (!out) return;
    swap(NSApplication.class, @selector(activateIgnoringOtherApps:), NO, ^(id me, BOOL b) { (void)me; (void)b; }); swap(NSApplication.class, @selector(activate), NO, ^(id me) { (void)me; });
    swap(NSRunningApplication.class, @selector(activateWithOptions:), NO, ^BOOL(id me, NSUInteger o) { (void)me; (void)o; return YES; });
    swap(NSApplication.class, @selector(isActive), NO, ^BOOL(id me) { (void)me; return YES; });
    swap(NSApplication.class, @selector(keyWindow), NO, ^NSWindow *(id me) { (void)me; return front(); }); swap(NSApplication.class, @selector(mainWindow), NO, ^NSWindow *(id me) { (void)me; return mainW(); });
    swap(NSWindow.class, @selector(isKeyWindow), NO, ^BOOL(NSWindow *me) { return me == front(); }); swap(NSWindow.class, @selector(isMainWindow), NO, ^BOOL(NSWindow *me) { return me == mainW(); });
    for (NSString *n in @[@"hasKeyAppearance", @"_hasKeyAppearance", @"hasMainAppearance", @"_hasMainAppearance", @"_hasActiveAppearance", @"_hasActiveControls", @"_isActiveAndOnScreen"]) swap(NSWindow.class, NSSelectorFromString(n), NO, ^BOOL(NSWindow *me) { return me == front() || me == mainW(); });
    swap(NSWindow.class, @selector(occlusionState), NO, ^NSUInteger(id me) { (void)me; return NSWindowOcclusionStateVisible; });
    // Behind what the person at this Mac has open: shown, never in front.
    swap(NSWindow.class, @selector(orderFrontRegardless), NO, ^(NSWindow *me) { [me orderBack:nil]; });
    { Method mk = class_getInstanceMethod(NSWindow.class, @selector(makeKeyAndOrderFront:)); method_setImplementation(mk, imp_implementationWithBlock(^(NSWindow *me, id s) { (void)s; [me orderBack:nil]; [me becomeKeyWindow]; })); }
    { Method ml = class_getClassMethod(NSEvent.class, @selector(mouseLocation)); NSPoint (*was)(id, SEL) = (void *)method_getImplementation(ml); method_setImplementation(ml, imp_implementationWithBlock(^NSPoint(id me) { return g_mouse_on ? g_mouse : was(me, @selector(mouseLocation)); })); }
    { Method ml = class_getInstanceMethod(NSWindow.class, @selector(mouseLocationOutsideOfEventStream)); NSPoint (*was)(id, SEL) = (void *)method_getImplementation(ml); method_setImplementation(ml, imp_implementationWithBlock(^NSPoint(NSWindow *me) { return g_mouse_on ? [me convertPointFromScreen:g_mouse] : was(me, @selector(mouseLocationOutsideOfEventStream)); })); }
    // A window that lies behind others: its frames go out at once and do not wait for a screen that shows it.
    { Method nd = class_getInstanceMethod(CAMetalLayer.class, @selector(nextDrawable)); id (*was)(id, SEL) = (void *)method_getImplementation(nd); method_setImplementation(nd, imp_implementationWithBlock(^id(CAMetalLayer *me) { if (me.displaySyncEnabled) me.displaySyncEnabled = NO; id dr = was(me, @selector(nextDrawable)); static int once; if (!once++ && getenv("FIRST")) { [(id<MTLDrawable>)dr addPresentedHandler:^(id<MTLDrawable> q) { (void)q; }]; fprintf(stderr, "first %.6f\n", clock_gettime_nsec_np(CLOCK_REALTIME) / 1e9); fflush(stderr); } return dr; })); }
    swap(NSPasteboard.class, @selector(generalPasteboard), YES, ^NSPasteboard *(id me) { (void)me; return [NSPasteboard pasteboardWithName:@"org.vulti.blood.ship.test"]; });
    swap(NSEvent.class, @selector(pressedMouseButtons), YES, ^NSUInteger(id me) { (void)me; return g_down; });
    [NSNotificationCenter.defaultCenter addObserverForName:NSMenuDidBeginTrackingNotification object:nil queue:nil usingBlock:^(NSNotification *n) { g_menu = n.object; }];
    [NSThread detachNewThreadWithBlock:^{ for (;;) { FILE *f = fopen(path.UTF8String, "r"); if (!f) return; char l[2000]; while (fgets(l, sizeof l, f)) { @autoreleasepool { NSString *s = [@(l) stringByTrimmingCharactersInSet:NSCharacterSet.newlineCharacterSet]; if (!s.length) continue; NSArray *a = [s componentsSeparatedByString:@"\t"];
        if ([a[0] isEqual:@"wait"]) { usleep((useconds_t)([a[1] doubleValue] * 1e6)); fprintf(out, "ok wait\n"); fflush(out); continue; }
        if ([a[0] isEqual:@"until"]) { __block BOOL ok = NO; int i = 0, n = a.count > 2 ? [a[2] intValue] * 10 : 100; for (; i < n && !ok; i++) { dispatch_sync(dispatch_get_main_queue(), ^{ ok = find(a[1]) != nil; }); if (!ok) usleep(100000); } fprintf(out, "%s until %s %.1f s\n", ok ? "ok" : "FAIL", [a[1] UTF8String], i / 10.0); fflush(out); continue; }
        if ([a[0] isEqual:@"say"]) { fprintf(out, "== %s\n", [a[1] UTF8String]); fflush(out); continue; }
        __block NSString *r = nil; dispatch_semaphore_t g = dispatch_semaphore_create(0); BOOL modal = [a[0] isEqual:@"press"] || [a[0] isEqual:@"showmenu"];
        CFRunLoopPerformBlock(CFRunLoopGetMain(), kCFRunLoopCommonModes, ^{ @try { r = run(a); } @catch (NSException *e) { r = [@"EXCEPTION " stringByAppendingString:e.reason ?: @""]; } dispatch_semaphore_signal(g); }); CFRunLoopWakeUp(CFRunLoopGetMain());
        long late = dispatch_semaphore_wait(g, dispatch_time(0, (int64_t)((modal ? 1.5 : 15) * 1e9))); fprintf(out, "%s: %s\n", [s UTF8String], late ? (modal ? "still in it (a menu or an alert is open)" : "NO ANSWER") : r.UTF8String); fflush(out); } } fclose(f); } }];
}
