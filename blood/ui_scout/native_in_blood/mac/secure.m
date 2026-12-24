// NSSecureTextField at a rectangle Blood's layout keeps free (`View.surface`).
// Each sits in a box of its own, which is the part of it that is in view.
#import "nib.h"

@interface NibField : NSSecureTextField <NSTextFieldDelegate>
@property uint64_t host;
@property uint32_t slot;
@property BOOL placed;
@end

static NSMutableDictionary<NSNumber *, NibField *> *g_fields;

static void leave(NibField *f, BOOL back) {
    // Blood's own focus is on the stop under this field, so its own Tab knows
    // what comes next: hand it the key.
    NSWindow *w = f.window;
    [w makeFirstResponder:nib_canvas(w)];
    NSString *tab = back ? @"\x19" : @"\t";
    [NSApp postEvent:[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:back ? NSEventModifierFlagShift : 0
                                     timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:w.windowNumber context:nil
                                    characters:tab charactersIgnoringModifiers:tab isARepeat:NO keyCode:48] atStart:YES];
}

@implementation NibField
- (BOOL)becomeFirstResponder {
    BOOL ok = [super becomeFirstResponder];
    if (ok) nib_push((NibEvent){ .host = self.host, .kind = NIB_FOCUS, .id = self.slot });
    return ok;
}
- (BOOL)control:(NSControl *)c textView:(NSTextView *)t doCommandBySelector:(SEL)s {
    (void)c, (void)t;
    if (s == @selector(insertTab:) || s == @selector(insertBacktab:)) return leave(self, s == @selector(insertBacktab:)), YES;
    uint32_t kind = s == @selector(insertNewline:) ? NIB_SUBMIT : s == @selector(cancelOperation:) ? NIB_CANCEL : 0;
    if (!kind) return NO;
    nib_push((NibEvent){ .host = self.host, .kind = kind, .id = self.slot });
    return YES;
}
@end

NSSecureTextField *nib_field(uint32_t slot) { return g_fields[@(slot)]; }

static void wipe(NibField *f) {
    NSMutableString *held = ((NSTextView *)f.currentEditor).textStorage.mutableString;
    if (held.length) [held replaceCharactersInRange:NSMakeRange(0, held.length)
                                         withString:[@"" stringByPaddingToLength:held.length withString:@"x" startingAtIndex:0]];
    f.stringValue = @"";
}

// Between begin and end, every field Blood still lays out is placed; end wipes
// and removes the others. The rectangle and the part in view come from Blood.
void nib_secure_begin(uint64_t host) {
    for (NibField *f in g_fields.allValues) if (f.host == host) f.placed = NO;
}

void nib_secure_place(uint64_t host, uint32_t slot, const float r[4], size_t rn, const float c[4], size_t cn,
                      uint32_t visible, const uint8_t *label, size_t ln) {
    NSWindow *w = nib_window(host);
    NSView *canvas = nib_canvas(w);
    if (!canvas || rn != 4 || cn != 4) return;
    NibField *f = g_fields[@(slot)];
    if (!f) {
        f = [[NibField alloc] initWithFrame:NSZeroRect];
        f.host = host, f.slot = slot, f.delegate = f;
        f.accessibilityLabel = f.placeholderString = nib_text(label, ln);
        f.bezelStyle = NSTextFieldRoundedBezel;
        NSView *box = [[NSView alloc] initWithFrame:NSZeroRect];
        box.clipsToBounds = YES;
        // Keeps it near its place while a window edge is dragged, when Blood's loop is stopped.
        box.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
        f.autoresizingMask = NSViewWidthSizable;
        [box addSubview:f];
        [w.contentView addSubview:box positioned:NSWindowAbove relativeTo:canvas];
        if (!g_fields) g_fields = [NSMutableDictionary new];
        g_fields[@(slot)] = f;
    }
    f.placed = YES;
    NSRect full = NSMakeRect(r[0], r[1], r[2], r[3]);
    NSRect seen = visible ? NSIntersectionRect(NSIntersectionRect(full, NSMakeRect(c[0], c[1], c[2], c[3])), canvas.bounds) : NSZeroRect;
    NSView *box = f.superview;
    box.hidden = NSIsEmptyRect(seen);
    if (box.hidden) return;
    NSRect at = [w.contentView convertRect:seen fromView:canvas];
    NSRect in = NSMakeRect(NSMinX(full) - NSMinX(seen), NSMaxY(seen) - NSMaxY(full), NSWidth(full), NSHeight(full));
    if (!NSEqualRects(box.frame, at)) box.frame = at;
    if (!NSEqualRects(f.frame, in)) f.frame = in;
}

void nib_secure_end(uint64_t host) {
    for (NibField *f in g_fields.allValues) {
        // Gone from the layout, or its window is closed.
        if (nib_window(f.host) && (f.host != host || f.placed)) continue;
        wipe(f);
        if (f.currentEditor) [f.window makeFirstResponder:nib_canvas(f.window)];
        [f.superview removeFromSuperview];
        [g_fields removeObjectForKey:@(f.slot)];
    }
}

void nib_secure_focus(uint32_t slot) {
    NibField *f = g_fields[@(slot)];
    if (f && !f.currentEditor && !f.superview.hidden) [f.window makeFirstResponder:f];
}

void nib_secure_leave(uint64_t host) {
    for (NibField *f in g_fields.allValues)
        if (f.host == host && f.currentEditor) [f.window makeFirstResponder:nib_canvas(f.window)];
}

// The text as UTF-8 into the caller's buffer, and the field emptied. Returns
// its length, or -1 when there is no room (then nothing is taken). AppKit's
// own copies are written over where it lets us reach them.
int64_t nib_secure_take(uint32_t slot, uint8_t *out, size_t cap) {
    NibField *f = g_fields[@(slot)];
    if (!f) return 0;
    @autoreleasepool {
        CFStringRef s = (__bridge CFStringRef)f.stringValue;
        CFIndex n = CFStringGetLength(s), used = 0;
        if (CFStringGetBytes(s, CFRangeMake(0, n), kCFStringEncodingUTF8, 0, false, out, (CFIndex)cap, &used) != n) return -1;
        wipe(f);
        return used;
    }
}
