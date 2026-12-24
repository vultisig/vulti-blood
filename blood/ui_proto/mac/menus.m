// Menu bar items, a context menu, and a status item. Each choice is an event.
#import "up.h"

@interface UpTarget : NSObject
@end
@implementation UpTarget
- (void)pick:(NSMenuItem *)i { up_push((UpEvent){ .kind = UP_MENU, .id = (uint32_t)i.tag }); }
@end

static UpTarget *g_target;
static NSStatusItem *g_status;
static NSMutableSet<NSNumber *> *g_hosts;

// "id|title|key" lines; id 0 is there but cannot be chosen, "-" is a line.
static NSArray<NSMenuItem *> *items(const uint8_t *p, size_t n) {
    if (!g_target) g_target = [UpTarget new];
    NSMutableArray *out = [NSMutableArray new];
    for (NSString *line in [up_text(p, n) componentsSeparatedByString:@"\n"]) {
        NSArray<NSString *> *a = [line componentsSeparatedByString:@"|"];
        if (a.count != 3) { [out addObject:NSMenuItem.separatorItem]; continue; }
        NSMenuItem *i = [[NSMenuItem alloc] initWithTitle:a[1] action:a[0].intValue ? @selector(pick:) : nil keyEquivalent:a[2]];
        i.target = g_target, i.tag = a[0].intValue;
        [out addObject:i];
    }
    return out;
}
static NSMenu *menu(const uint8_t *p, size_t n) {
    NSMenu *m = [NSMenu new];
    for (NSMenuItem *i in items(p, n)) [m addItem:i];
    return m;
}

// Blood builds its menu bar once, with its first window: call this after. A
// menu Blood has already (View) gets the items on top of its own.
int32_t up_menubar(uint32_t at, const uint8_t *title, size_t tn, const uint8_t *lines, size_t n) {
    NSMenu *bar = NSApp.mainMenu;
    if (!bar) return 0;
    NSString *name = up_text(title, tn);
    for (NSMenuItem *top in bar.itemArray) {
        if (![top.submenu.title isEqualToString:name]) continue;
        [top.submenu insertItem:NSMenuItem.separatorItem atIndex:0];
        for (NSMenuItem *i in items(lines, n).reverseObjectEnumerator) [top.submenu insertItem:i atIndex:0];
        return 1;
    }
    NSMenuItem *top = [NSMenuItem new];
    top.submenu = menu(lines, n);
    top.submenu.title = name;
    [bar insertItem:top atIndex:MIN((NSInteger)at, bar.numberOfItems)];
    return 1;
}

int32_t up_status(const uint8_t *symbol, size_t sn, const uint8_t *lines, size_t n) {
    g_status = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    g_status.button.image = [NSImage imageWithSystemSymbolName:up_text(symbol, sn) accessibilityDescription:@"Vulti prototype"];
    g_status.menu = menu(lines, n);
    return g_status.button != nil;
}

// Right-clicks (and Control-clicks) on what Blood draws in this window.
void up_right_clicks(uint64_t host) {
    if (!g_hosts) {
        g_hosts = [NSMutableSet new];
        [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskRightMouseDown | NSEventMaskLeftMouseDown handler:^NSEvent *(NSEvent *e) {
            if (e.type == NSEventTypeLeftMouseDown && !(e.modifierFlags & NSEventModifierFlagControl)) return e;
            for (NSNumber *h in g_hosts) {
                NSWindow *w = up_window(h.unsignedLongLongValue);
                NSView *canvas = up_canvas(w), *frame = w.contentView.superview;
                if (!w || e.window != w || [frame hitTest:[frame.superview ?: frame convertPoint:e.locationInWindow fromView:nil]] != canvas) continue;
                NSPoint p = [canvas convertPoint:e.locationInWindow fromView:nil];
                up_push((UpEvent){ .host = h.unsignedLongLongValue, .kind = UP_RIGHT, .x = p.x, .y = p.y });
                return nil;
            }
            return e;
        }];
    }
    [g_hosts addObject:@(host)];
}

// Shows a menu at a point and returns when it is closed.
void up_context(uint64_t host, float x, float y, const uint8_t *lines, size_t n) {
    NSView *canvas = up_canvas(up_window(host));
    if (canvas) [menu(lines, n) popUpMenuPositioningItem:nil atLocation:NSMakePoint(x, y) inView:canvas];
}
