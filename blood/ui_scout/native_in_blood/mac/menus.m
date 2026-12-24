// Menu bar items, a context menu, and a status item. Each choice is an event.
#import "nib.h"

@interface NibTarget : NSObject
@end
@implementation NibTarget
- (void)pick:(NSMenuItem *)i { nib_push((NibEvent){ .kind = NIB_MENU, .id = (uint32_t)i.tag }); }
@end

static NibTarget *g_target;
static NSStatusItem *g_status;
static NSMutableSet<NSNumber *> *g_hosts;

NSMenuItem *nib_item(NSString *title, NSString *key, uint32_t id) {
    if (!g_target) g_target = [NibTarget new];
    NSMenuItem *i = [[NSMenuItem alloc] initWithTitle:title action:@selector(pick:) keyEquivalent:key];
    i.target = g_target, i.tag = id;
    return i;
}

// "id|title|key" lines.
static NSMenu *menu(const uint8_t *p, size_t n) {
    NSMenu *m = [NSMenu new];
    for (NSString *line in [nib_text(p, n) componentsSeparatedByString:@"\n"]) {
        NSArray<NSString *> *a = [line componentsSeparatedByString:@"|"];
        [m addItem:a.count == 3 ? nib_item(a[1], a[2], (uint32_t)a[0].intValue) : NSMenuItem.separatorItem];
    }
    return m;
}

// Blood builds its menu bar once, with its first window: call this after.
int32_t nib_menubar_add(const uint8_t *title, size_t tn, const uint8_t *items, size_t n) {
    if (!NSApp.mainMenu) return 0;
    NSMenuItem *top = [NSMenuItem new];
    top.submenu = menu(items, n);
    top.submenu.title = nib_text(title, tn);
    [NSApp.mainMenu insertItem:top atIndex:1];
    return 1;
}

int32_t nib_status_add(const uint8_t *title, size_t tn, const uint8_t *items, size_t n) {
    g_status = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    g_status.button.title = nib_text(title, tn);
    g_status.menu = menu(items, n);
    return g_status.button != nil;
}

// Right-clicks (and Control-clicks) on what Blood draws in this window.
void nib_right_clicks(uint64_t host) {
    if (!g_hosts) {
        g_hosts = [NSMutableSet new];
        [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskRightMouseDown | NSEventMaskLeftMouseDown handler:^NSEvent *(NSEvent *e) {
            if (e.type == NSEventTypeLeftMouseDown && !(e.modifierFlags & NSEventModifierFlagControl)) return e;
            for (NSNumber *h in g_hosts) {
                NSWindow *w = nib_window(h.unsignedLongLongValue);
                NSView *canvas = nib_canvas(w), *frame = w.contentView.superview;
                if (!w || e.window != w || [frame hitTest:[frame.superview ?: frame convertPoint:e.locationInWindow fromView:nil]] != canvas) continue;
                NSPoint p = [canvas convertPoint:e.locationInWindow fromView:nil];
                nib_push((NibEvent){ .host = h.unsignedLongLongValue, .kind = NIB_RIGHT, .x = p.x, .y = p.y });
                return nil;
            }
            return e;
        }];
    }
    [g_hosts addObject:@(host)];
}

// Shows a menu at a point and returns when it is closed.
void nib_context(uint64_t host, float x, float y, const uint8_t *items, size_t n) {
    NSView *canvas = nib_canvas(nib_window(host));
    if (canvas) [menu(items, n) popUpMenuPositioningItem:nil atLocation:NSMakePoint(x, y) inView:canvas];
}
