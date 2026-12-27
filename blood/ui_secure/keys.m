// The Mac shell's own event pump (cut out of shell_mac.m by cut_poll.py) with several events waiting
// at once: does a key reach the field that has the focus when its turn comes? Runs on Linux over the
// stand-in for AppKit in mac/ui-probes/a11y/fake; the queue, the windows and the app are made up here.
#import <Cocoa/Cocoa.h>
#include <math.h>
#include <pthread.h>
#include <string.h>
#include "ui_abi.h"
#include "../ui_ime.h"
#include "../ui_inbox.h"
static void ui_secret_wipe(void *p, size_t n) { memset(p, 0, n); }
#if __has_include("../ui_key_hold.h")
#include "../ui_key_hold.h"
#define MENDED 1
#else
#define MENDED 0
#endif

#define INBOX_CAP 256
#define PER_POLL 32u
#define nil ((id)0)
typedef unsigned long long NSEventMask; typedef unsigned long NSEventModifierFlags; typedef unsigned long NSEventType; typedef double NSTimeInterval;
enum { NSEventTypeLeftMouseDown = 1, NSEventTypeLeftMouseUp, NSEventTypeRightMouseDown, NSEventTypeRightMouseUp, NSEventTypeMouseMoved,
    NSEventTypeLeftMouseDragged, NSEventTypeRightMouseDragged, NSEventTypeKeyDown = 10, NSEventTypeKeyUp, NSEventTypeFlagsChanged,
    NSEventTypeApplicationDefined = 15, NSEventTypeScrollWheel = 22, NSEventTypeOtherMouseDown = 25, NSEventTypeOtherMouseUp, NSEventTypeOtherMouseDragged };
#define M(n) NSEventMask##n = 1ull << NSEventType##n
static const NSEventMask M(LeftMouseDown), M(LeftMouseUp), M(RightMouseDown), M(RightMouseUp), M(KeyDown), M(KeyUp), M(FlagsChanged),
    M(OtherMouseDown), M(OtherMouseUp), M(MouseMoved), M(LeftMouseDragged), M(RightMouseDragged), M(OtherMouseDragged), M(ScrollWheel), NSEventMaskAny = ~0ull;
#define NSDefaultRunLoopMode @"default"

@interface NSDate : NSObject
+ (NSDate *)distantPast;
+ (NSDate *)dateWithTimeIntervalSinceNow:(NSTimeInterval)s;
@end
static int slept; static double longest;
@implementation NSDate
+ (NSDate *)distantPast { return nil; }
+ (NSDate *)dateWithTimeIntervalSinceNow:(NSTimeInterval)s { slept++; if (s > longest) longest = s; return nil; }
@end
@interface NSEvent : NSObject { @public NSEventType type_; NSString *chars_; unsigned short code_; NSWindow *win_; NSEventModifierFlags flags_; }
@property (readonly) NSEventType type; @property (readonly) NSWindow *window; @property (readonly) NSString *characters;
@property (readonly) NSString *charactersIgnoringModifiers; @property (readonly) NSEventModifierFlags modifierFlags; @property (readonly) unsigned short keyCode;
@property (readonly) BOOL isARepeat; @property (readonly) NSInteger buttonNumber; @property (readonly) NSPoint locationInWindow;
@property (readonly) BOOL hasPreciseScrollingDeltas; @property (readonly) CGFloat scrollingDeltaX, scrollingDeltaY; @property (readonly) NSUInteger phase, momentumPhase;
- (NSString *)charactersByApplyingModifiers:(NSEventModifierFlags)f;
+ (NSUInteger)pressedMouseButtons;
@end
@implementation NSEvent
- (NSEventType)type { return type_; }
- (NSWindow *)window { return win_; }
- (NSString *)characters { return chars_; }
- (NSString *)charactersIgnoringModifiers { return chars_; }
- (NSString *)charactersByApplyingModifiers:(NSEventModifierFlags)f { (void)f; return chars_; }
- (NSEventModifierFlags)modifierFlags { return flags_; }
- (unsigned short)keyCode { return code_; }
- (BOOL)isARepeat { return NO; }
- (NSInteger)buttonNumber { return 0; }
- (NSPoint)locationInWindow { return NSMakePoint(5, 5); }
- (BOOL)hasPreciseScrollingDeltas { return NO; }
- (CGFloat)scrollingDeltaX { return 0; }
- (CGFloat)scrollingDeltaY { return 0; }
- (NSUInteger)phase { return 0; }
- (NSUInteger)momentumPhase { return 0; }
+ (NSUInteger)pressedMouseButtons { return 0; }
@end
@class UiMetalView;
static void method_types(UiMetalView *v, const char *c);
@interface UiMetalView : NSView { @public char seen[256]; }
@property (readonly) NSRect bounds; @property (readonly) id inputContext;
- (NSRect)bounds;
- (NSPoint)convertPoint:(NSPoint)p fromView:(NSView *)v;
- (void)interpretKeyEvents:(NSArray *)a;
- (void)discardMarkedText;
@end
@implementation UiMetalView
- (NSRect)bounds { return NSMakeRect(0, 0, 100, 100); }
- (NSPoint)convertPoint:(NSPoint)p fromView:(NSView *)v { (void)v; return p; }
- (id)inputContext { return self; }
- (void)discardMarkedText {}
// The input method: what it got to see.
- (void)interpretKeyEvents:(NSArray *)a { const char *c = [[(NSEvent *)[a firstObject] characters] UTF8String]; strcat(seen, c); method_types(self, c); }
@end
@interface NSWindow (More)
@property (readonly) BOOL isKeyWindow; @property (readonly) id firstResponder;
- (void)makeKeyAndOrderFront:(id)x;
- (BOOL)makeFirstResponder:(id)x;
@end
@implementation NSWindow (More)
- (BOOL)isKeyWindow { return YES; }
- (id)firstResponder { return nil; }
- (void)makeKeyAndOrderFront:(id)x { (void)x; }
- (BOOL)makeFirstResponder:(id)x { (void)x; return YES; }
@end

typedef struct MacShell {
    pthread_mutex_t mu; pthread_cond_t cv; uint64_t handle;
#if MENDED
    UiKeyHold key_hold;
#endif
    HostEvent inbox[INBOX_CAP]; uint32_t inbox_head, inbox_tail;
    bool headless, queued_resize_synthetic, quit_pending, wake_pending, fd_overflow, tabbed, is_panel, pointer_on_sibling;
    uint32_t quit_pending_mods; uint64_t quit_pending_ns, last_tick_ns;
    UiImeCursor ime_cursor; char ime_preedit[UI_IME_BUF_CAP]; uint32_t ime_preedit_len, ime_preedit_sel_start, ime_preedit_sel_end;
    UiImeCommitQueue ime_commits; bool ime_handled_key, ime_in_key, ime_had_preedit, ime_key_repeat; float ui_scale;
    uint8_t left_drag_owner, right_drag_owner, middle_drag_owner; NSView *left_drag_sibling, *right_drag_sibling, *middle_drag_sibling;
    UiMetalView *metal_view, *overlay_metal_view; NSWindow *window;
} MacShell;
@interface UiMetalView (Hidden)
@property (readonly) BOOL isHidden;
@end
@implementation UiMetalView (Hidden)
- (BOOL)isHidden { return YES; }
@end
static MacShell sh[2];
static int g_shells;
typedef uint64_t (*UiLiveEventFn)(uint64_t, const HostEvent *, uint64_t);
typedef struct { UiLiveEventFn fn; uint64_t ctx; bool active, in_appkit_send, in_callback; } LivePollScope;
static LivePollScope tl_live_poll;
static MacShell *borrow_shell(uint64_t h) { return h ? &sh[h - 1] : NULL; }
static void end_shell_borrow(MacShell *s) { (void)s; }
static void shell_borrow_cleanup(MacShell **s) { (void)s; }
#define BORROW_SHELL(var, host) MacShell *var = borrow_shell(host)
static MacShell *borrow_shell_for_nswindow(NSWindow *w, uint64_t *h) {
    for (int i = 0; i < 2; i++) if (w && sh[i].window == w) { *h = (uint64_t)i + 1; return &sh[i]; }
    return NULL;
}
static bool ui_host_table_for_each(int *t, bool (*f)(void *, void *), void *ctx) {
    (void)t;
    for (int i = 0; i < 2; i++) if (sh[i].handle && f(&sh[i], ctx)) return true;
    return false;
}
static uint64_t shell_now_ns(const MacShell *s) { (void)s; return 7u; }
static uint64_t poll_headless_shell(uint64_t h, MacShell *s, uint64_t w, HostEvent *e, uint64_t n, UiLiveEventFn f, uint64_t c) {
    (void)h; (void)s; (void)w; (void)e; (void)n; (void)f; (void)c; return 0; }
static void flush_fd_overflow(uint64_t h, MacShell *s) { (void)h; (void)s; }
static bool inbox_flush_quit_locked(MacShell *s) { (void)s; return false; }
static bool inbox_flush_repaint_locked(MacShell *s) { (void)s; return false; }
static bool any_live_inbox_pending(void) { return sh[0].inbox_head != sh[0].inbox_tail || sh[1].inbox_head != sh[1].inbox_tail; }
static uint64_t inbox_drain_locked(MacShell *s, HostEvent *out, uint64_t cap) {
    uint64_t n = 0;
    while (n < cap && s->inbox_head != s->inbox_tail) { out[n++] = s->inbox[s->inbox_head]; s->inbox_head = (s->inbox_head + 1u) % INBOX_CAP; }
    return n;
}
static bool shell_has_sibling(MacShell *s, bool under_overlay_only) { (void)s; return false; }
static NSView *hosted_sibling_root(const MacShell *s, NSView *v) { (void)s; (void)v; return nil; }
static bool hosted_sibling_for_view(const MacShell *s, NSView *v) { (void)s; (void)v; return false; }
static bool shell_overlay_blocks_view(const MacShell *s, bool o, NSView *v) { (void)s; (void)o; (void)v; return false; }
static bool shell_key_goes_to_sibling(MacShell *s, bool a, bool b) { (void)s; (void)a; (void)b; return false; }
static NSView *shell_hit_view(const MacShell *s, NSPoint p) { (void)s; (void)p; return nil; }
static void sync_close_menu_item(bool t) { (void)t; }
static void sys_note_input(NSEvent *e) { (void)e; }
static bool event_is_close_key(NSEvent *e) { (void)e; return false; }
static bool menu_bar_perform_key(NSEvent *e, bool skip) { (void)e; (void)skip; return false; }
static uint32_t translate_mods(NSEventModifierFlags f) { return (uint32_t)f; }
static uint32_t pack_wheel_mods(NSEventModifierFlags f, NSUInteger a, NSUInteger b, bool p) { (void)f; (void)a; (void)b; (void)p; return 0; }
enum { TAB = 9, ENTER = 13 };
static int32_t named_key_code(unsigned short code) { return code == 48 ? 9 : code == 36 ? 13 : code == 51 ? 127 : code == 49 ? ' ' : code == 126 ? 0xF700 : 0; }
#define UI_KEY_SPACE ' '
static uint32_t first_scalar(NSString *s) { return (uint8_t)[s UTF8String][0]; }
static void CFRelease(const void *p) { (void)p; }
@interface NSString (Units)
- (unichar)characterAtIndex:(NSUInteger)i;
@end
@implementation NSString (Units)
- (unichar)characterAtIndex:(NSUInteger)i {
    const char *s = [self UTF8String]; size_t n = strlen(s);
    for (size_t at = 0; at < n;) {
        uint32_t c = ui_utf8_scalar_at((const uint8_t *)s, n, at);
        if (i == 0) return (unichar)(c < 0x10000 ? c : 0xD800 + ((c - 0x10000) >> 10));
        if (c >= 0x10000 && --i == 0) return (unichar)(0xDC00 + ((c - 0x10000) & 0x3FF));
        i--; at += c < 0x80 ? 1 : c < 0x800 ? 2 : c < 0x10000 ? 3 : 4;
    }
    return 0;
}
@end
// A keyboard layout made up here: letters and digits by a table, Option and `e` is a dead acute.
typedef uint32_t UInt32, OptionBits; typedef uint16_t UniChar; typedef unsigned long UniCharCount; typedef int OSStatus; typedef const void *CFDataRef, *TISInputSourceRef;
typedef struct { int none; } UCKeyboardLayout;
enum { noErr = 0, shiftKey = 1 << 9, alphaLock = 1 << 10, optionKey = 1 << 11, kUCKeyActionDown = 0, kUCKeyTranslateNoDeadKeysMask = 1, kTISPropertyUnicodeKeyLayoutData = 0 };
enum { NSEventModifierFlagCapsLock = 1 << 16, NSEventModifierFlagShift = 1 << 17, NSEventModifierFlagOption = 1 << 19 };
static const char LAYOUT[] = "asdfhgzxcv\0bqweryt123465=97-80]ou[ip\0lj'k;\\,/nm.";
static bool no_layout;
static TISInputSourceRef TISCopyCurrentKeyboardLayoutInputSource(void) { return LAYOUT; }
static const void *TISGetInputSourceProperty(TISInputSourceRef s, int k) { (void)k; return no_layout ? NULL : s; }
static const uint8_t *CFDataGetBytePtr(CFDataRef d) { return d; }
static uint32_t LMGetKbdType(void) { return 0; }
static OSStatus UCKeyTranslate(const UCKeyboardLayout *l, uint16_t code, int act, UInt32 mods, UInt32 type, OptionBits o, UInt32 *dead, UniCharCount cap, UniCharCount *got, UniChar *u) {
    (void)l; (void)act; (void)type; (void)cap; *got = 0;
    bool option = mods & (optionKey >> 8), acute = option && code == 14;
    if (acute && !(o & kUCKeyTranslateNoDeadKeysMask)) { *dead = 1; return noErr; }
    if (code != 49 && (code >= sizeof LAYOUT - 1 || !LAYOUT[code])) return noErr;
    UniChar c = acute ? 0xB4 : code == 49 ? ' ' : (UniChar)LAYOUT[code];
    if ((mods & (shiftKey >> 8)) && c >= 'a' && c <= 'z') c -= 32;
    if (*dead) { *dead = 0; if (c == 'e') { u[(*got)++] = 0xE9; return noErr; } u[(*got)++] = 0xB4; if (c == ' ') return noErr; }
    u[(*got)++] = c; return noErr;
}
static bool secure_input;
static void sync_secure_input(NSWindow *w) { (void)w; secure_input = sh[0].ime_cursor.active == UI_IME_SECURE || sh[1].ime_cursor.active == UI_IME_SECURE; }

static NSEvent *queue[512]; static unsigned queued;
@interface App : NSObject
@property (readonly) NSWindow *keyWindow;
- (NSEvent *)nextEventMatchingMask:(NSEventMask)m untilDate:(NSDate *)d inMode:(NSString *)i dequeue:(BOOL)q;
- (void)sendEvent:(NSEvent *)e;
- (void)updateWindows;
@end
static bool inbox_push(MacShell *s, HostEvent ev);
static void command(NSEvent *e);
@implementation App
- (NSWindow *)keyWindow { return sh[0].window; }
// The first event that fits; the others stay where they are, as in AppKit.
- (NSEvent *)nextEventMatchingMask:(NSEventMask)m untilDate:(NSDate *)d inMode:(NSString *)i dequeue:(BOOL)q {
    (void)d; (void)i;
    for (unsigned k = 0; k < queued; k++) if (m & (1ull << queue[k]->type_)) {
        NSEvent *e = queue[k];
        if (!q) return e;
        memmove(&queue[k], &queue[k + 1], (--queued - k) * sizeof *queue);
        return e;
    }
    return nil;
}
// A click comes back by the view's mouseDown:.
- (void)sendEvent:(NSEvent *)e { uint64_t h; if (e->type_ == NSEventTypeLeftMouseDown) inbox_push(borrow_shell_for_nswindow(e->win_, &h), (HostEvent){ .kind = 4u }); if (e->type_ == NSEventTypeApplicationDefined + 1) command(e); }
- (void)updateWindows {}
@end
static App *NSApp;
#include "cut.inc"
static void method_types(UiMetalView *v, const char *c) {
    for (int i = 0; i < 2; i++) if (sh[i].metal_view == v) {
        uint32_t n = ui_ime_commit_queue_push(&sh[i].ime_commits, (const uint8_t *)c, strlen(c));
        inbox_push(&sh[i], (HostEvent){ .kind = UI_EV_COMMIT, .a = (int32_t)n, .b = (uint8_t)c[0] });
    }
}

static int bad, checks;
#define CHECK(x) do { checks++; if (!(x)) { printf("keys.m:%d: %s\n", __LINE__, #x); bad++; } } while (0)

// The app: each window has the fields Name (0) and Password (1). Tab and a click go to the password,
// Enter too, but `slow` frames later, as when the field first has to be drawn or scrolled to.
static int field[2], due[2], slow, full, button; static char name[2][256], pw[2][256], leaked[256]; static unsigned moves, polls, plain;
static void tell(int w) {
    UiImeCursor c = { .active = field[w] == 2 ? 0u : field[w] ? UI_IME_SECURE : 1u, .pad = due[w] > 0 };
    blood_ui_set_ime_cursor((uint64_t)w + 1, &c, 1);
}
// What comes into the inbox without the pump: a menu chosen with the mouse, a Tab out of a native view.
static uint32_t by_command;
static void command(NSEvent *e) { uint64_t h; inbox_push(borrow_shell_for_nswindow(e->win_, &h), (HostEvent){ .kind = by_command, .a = by_command == UI_INBOX_EV_KEY ? TAB : 0 }); }
static char order[64];
static void add(char *to, char c) { size_t n = strlen(to); to[n] = c; to[n + 1] = 0; }
static void app_takes(int w, const HostEvent *e) {
    if (e->kind >= 3u && e->kind <= 6u) add(order, "m d u s"[(e->kind - 3u) * 2]);
    if (e->kind == UI_EV_SYSTEM || (e->kind == 5u && button)) field[w] = 1;
    if ((e->kind == UI_INBOX_EV_KEY && e->a == TAB) || e->kind == 4u) field[w] = 1;
    else if (field[w] == 2 && e->kind == UI_INBOX_EV_TEXT && e->b == 'u') field[w] = 1; // a command: unlock
    else if (e->kind == UI_INBOX_EV_KEY && e->a == ENTER) due[w] = slow;
    else if (e->kind == UI_EV_COMMIT) {
        plain += e->b != 0;
        uint8_t t[UI_IME_BUF_CAP]; uint32_t n = ui_ime_commit_queue_pop(&sh[w].ime_commits, t, sizeof t);
        for (uint32_t i = 0; i < n; i++) add(field[w] == 1 ? pw[w] : name[w], (char)t[i]);
        if (e->b && field[w] == 1) add(leaked, (char)e->b);
        if (full && e->b == full) field[w] = 1;
    } else if (e->kind == UI_INBOX_EV_TEXT) add(field[w] == 1 ? leaked : name[w], (char)e->b);
    else if (e->kind == UI_INBOX_EV_KEY && e->a > 32 && e->a < 127) add(field[w] == 1 ? leaked : name[w], (char)e->a);
    else if (e->kind == 3u) moves++;
}
// One turn of the app's loop, as `ui.app.Runner` runs it: every window polled, then all of it handled,
// then a frame, after which the host is told where the focus is.
static void turn(int windows) {
    static HostEvent ev[2][PER_POLL]; uint64_t n[2] = {0};
    for (int w = 0; w < windows; w++) { tell(w); }
    for (int w = 0; w < windows; w++) { n[w] = blood_ui_poll_impl((uint64_t)w + 1, w ? 0 : 16, ev[w], PER_POLL, NULL, 0); polls++; }
    for (int w = 0; w < windows; w++) {
        for (uint64_t i = 0; i < n[w]; i++) app_takes(w, &ev[w][i]);
        if (due[w] > 0 && --due[w] == 0) field[w] = 1;
    }
}
static void put(int w, NSEventType t, const char *c, unsigned short code) {
    NSEvent *e = [NSEvent alloc]; e->type_ = t; e->chars_ = [NSString stringWithUTF8String:c]; e->code_ = code; e->win_ = sh[w].window; queue[queued++] = e;
}
// Texts of single UTF-16 units, which UTF-8 has no way to write, and one that leaves its letters on the stack, as the system's do.
@interface Units : NSString { @public unichar u_[80]; NSUInteger n_; bool spills_; }
@end
__attribute__((noinline)) static void spill(const unichar *u, NSUInteger n) { volatile unichar deep[4096]; for (NSUInteger i = 0; i < n; i++) deep[i] = u[i]; }
@implementation Units
- (NSUInteger)length { return n_; }
- (unichar)characterAtIndex:(NSUInteger)i { if (spills_) spill(u_, n_); return u_[i]; }
@end
static Units *put_units(int w, const unichar *u, NSUInteger n) {
    Units *t = [Units alloc]; memcpy(t->u_, u, n * sizeof *u); t->n_ = n;
    put(w, NSEventTypeKeyDown, "", 0); queue[queued - 1]->chars_ = t; return t;
}
// How often `want` stands in what the calls before this one left below here.
__attribute__((noinline, no_sanitize("all"))) static int left_below(const unichar *want, size_t n) {
    volatile uint8_t *here = (volatile uint8_t *)__builtin_frame_address(0) - 256; int found = 0;
    for (size_t back = 0; back < 48 * 1024; back++) {
        volatile uint8_t *p = here - back; size_t k = 0;
        while (k < n * 2 && p[k] == ((const uint8_t *)want)[k]) k++;
        found += k == n * 2;
    }
    return found;
}
static void type(int w, const char *s) { for (; *s; s++) { char c[2] = { *s, 0 }; put(w, NSEventTypeKeyDown, c, *s == '\t' ? 48 : *s == '\n' ? 36 : 0); } }
static void fresh(void) {
    queued = 0; slow = full = button = 0; memset(order, 0, sizeof order); moves = polls = plain = 0; slept = 0; longest = 0; memset(leaked, 0, sizeof leaked); memset(name, 0, sizeof name); memset(pw, 0, sizeof pw);
    for (int w = 0; w < 2; w++) {
        memset(&sh[w], 0, sizeof sh[w]); pthread_mutex_init(&sh[w].mu, NULL); pthread_cond_init(&sh[w].cv, NULL);
        sh[w].handle = (uint64_t)w + 1; sh[w].ui_scale = 1; sh[w].window = [NSWindow alloc]; sh[w].metal_view = [UiMetalView alloc];
        field[w] = due[w] = 0; tell(w);
    }
}
#define SEEN(w) (sh[w].metal_view->seen)

int main(void) {
    NSApp = [App alloc];
    // Tab and a password in one turn: by keystrokes, as a password manager types them.
    fresh(); type(0, "\thunter2");
    for (int i = 0; i < 24; i++) turn(1);
    CHECK(strcmp(pw[0], "hunter2") == 0); CHECK(SEEN(0)[0] == 0); CHECK(leaked[0] == 0); CHECK(name[0][0] == 0); CHECK(secure_input);
    // A click into the field and the same.
    fresh(); put(0, NSEventTypeLeftMouseDown, "", 0); type(0, "hunter2");
    for (int i = 0; i < 24; i++) turn(1);
    CHECK(strcmp(pw[0], "hunter2") == 0); CHECK(SEEN(0)[0] == 0 && leaked[0] == 0);
    // A button acts when it is let go.
    fresh(); field[0] = 2; tell(0); button = 1; put(0, NSEventTypeLeftMouseUp, "", 0); type(0, "hunter2");
    for (int i = 0; i < 24; i++) turn(1);
    CHECK(strcmp(pw[0], "hunter2") == 0 && SEEN(0)[0] == 0 && leaked[0] == 0);
    // A command from the menu bar by the mouse, and the Tab with which a native view gives the focus
    // back, come into the inbox past the pump.
    for (int i = 0; i < 2; i++) {
        fresh(); by_command = i ? UI_INBOX_EV_KEY : UI_EV_SYSTEM; put(0, NSEventTypeApplicationDefined + 1, "", 0); type(0, "hunter2");
        for (int k = 0; k < 24; k++) turn(1);
        CHECK(strcmp(pw[0], "hunter2") == 0 && SEEN(0)[0] == 0 && leaked[0] == 0);
    }
    // After a stall a click and a move wait together: the move does not overtake the release. The
    // same for scrolling. With no button waiting, motion goes on while keys wait.
    fresh(); put(0, NSEventTypeLeftMouseDown, "", 0); put(0, NSEventTypeLeftMouseUp, "", 0); put(0, NSEventTypeMouseMoved, "", 0); put(0, NSEventTypeScrollWheel, "", 0);
    for (int i = 0; i < 6; i++) turn(1);
    CHECK(strcmp(order, "dums") == 0 || strcmp(order, "dumms") == 0);
    fresh(); type(0, "ab"); put(0, NSEventTypeMouseMoved, "", 0); turn(1);
    CHECK(strcmp(order, "m") == 0 && queued == 1);
    // With no field in focus a key may be a command that opens one.
    fresh(); field[0] = 2; tell(0); type(0, "uab");
    for (int i = 0; i < 24; i++) turn(1);
    CHECK(strcmp(pw[0], "ab") == 0 && name[0][0] == 0 && SEEN(0)[0] == 0 && leaked[0] == 0);
    // The field gets the focus some frames later: the keys wait, what is not a key does not.
    fresh(); slow = 5; type(0, "\nhunter2"); for (int i = 0; i < 3; i++) put(0, NSEventTypeMouseMoved, "", 0);
    turn(1); slept = 0; longest = 0;
    for (int i = 0; i < 2; i++) turn(1);
    CHECK(moves > 0 && pw[0][0] == 0);
    CHECK(slept > 0 && longest <= 0.004);
    for (int i = 0; i < 24; i++) turn(1);
    CHECK(strcmp(pw[0], "hunter2") == 0); CHECK(SEEN(0)[0] == 0 && leaked[0] == 0);
    // Plain text goes by way of the input method, one key a turn. The queue of committed texts has 16 places.
    fresh(); type(0, "by a program");
    for (int i = 0; i < 12; i++) turn(1);
    CHECK(queued == 0 && strcmp(SEEN(0), "by a program") == 0);
    fresh(); field[0] = 1; tell(0); type(0, "correct horse battery");
    for (int i = 0; i < 21; i++) turn(1);
    CHECK(queued == 0 && strcmp(pw[0], "correct horse battery") == 0 && SEEN(0)[0] == 0);
    // The app moves the focus by itself when a letter is typed, as from a field that is full.
    fresh(); full = '4'; type(0, "1234hunter2");
    for (int i = 0; i < 24; i++) turn(1);
    CHECK(strcmp(SEEN(0), "1234") == 0 && strcmp(pw[0], "hunter2") == 0 && leaked[0] == 0);
    // Two windows: the other one's events are taken while the first is polled.
    fresh(); type(1, "\thunter2");
    for (int i = 0; i < 24; i++) turn(2);
    CHECK(strcmp(pw[1], "hunter2") == 0); CHECK(SEEN(1)[0] == 0 && leaked[0] == 0 && pw[0][0] == 0);
    // More events before the Tab than one poll hands over.
    fresh(); for (int i = 0; i < 40; i++) put(0, NSEventTypeScrollWheel, "", 0); type(0, "\thunter2");
    for (int i = 0; i < 24; i++) turn(1);
    CHECK(strcmp(pw[0], "hunter2") == 0); CHECK(SEEN(0)[0] == 0 && leaked[0] == 0);
    // A window that nobody polls, or a focus that never comes, does not lock the keyboard for ever.
    // Then the keys of that window come as for a secret: not by the input method, nor in the event.
    fresh(); type(1, "\t"); type(0, "x"); type(1, "pw");
    for (int i = 0; i < 300; i++) turn(1);
    CHECK(strcmp(SEEN(0), "x") == 0 && queued == 0 && SEEN(1)[0] == 0);
    for (int i = 0; i < 3; i++) turn(2);
    CHECK(strcmp(pw[1], "pw") == 0 && leaked[0] == 0);
    fresh(); slow = 100000; type(0, "\ntwenty letters of it");
    for (int i = 0; i < 200; i++) turn(1);
    CHECK(queued == 20);
    for (int i = 0; i < 100; i++) turn(1);
    CHECK(queued == 0 && strcmp(name[0], "twenty letters of it") == 0 && SEEN(0)[0] == 0 && plain == 0);
    // A key press can bring a text of its own, which is not what its key types: from programs that type for a person,
    // all with key code 0. The text counts, as in AppKit's own fields, however long it is.
    #define SECRET() do { fresh(); field[0] = 1; tell(0); mac_secure_dead_reset(); } while (0)
    #define TURNS(n) for (int i = 0; i < (n); i++) turn(1)
    SECRET(); put(0, NSEventTypeKeyDown, "h", 0); put(0, NSEventTypeKeyDown, "9", 0); put(0, NSEventTypeKeyDown, "a", 0); TURNS(6);
    CHECK(strcmp(pw[0], "h9a") == 0 && leaked[0] == 0 && plain == 0 && SEEN(0)[0] == 0);
    SECRET(); put(0, NSEventTypeKeyDown, "correct h\xC3\xA9 \xF0\x9F\x94\x91 staple", 0); TURNS(3);
    CHECK(strcmp(pw[0], "correct h\xC3\xA9 \xF0\x9F\x94\x91 staple") == 0 && leaked[0] == 0);
    char all[200] = {0}; for (int i = 0; i < 63; i++) all[i] = 'b'; strcat(all, "\xF0\x9F\x94\x91"); for (int i = 0; i < 100; i++) strcat(all, "c");
    SECRET(); put(0, NSEventTypeKeyDown, all, 0); TURNS(3); CHECK(strcmp(pw[0], all) == 0);
    // Also under the code of a key that types nothing by itself, and with no layout to ask.
    SECRET(); put(0, NSEventTypeKeyDown, "xy", 36); put(0, NSEventTypeKeyDown, "z", 49); TURNS(4); CHECK(strcmp(pw[0], "xyz") == 0);
    SECRET(); no_layout = true; put(0, NSEventTypeKeyDown, "q", 12); TURNS(2); no_layout = false; CHECK(strcmp(pw[0], "q") == 0);
    // Return as a text is the key.
    SECRET(); slow = 9; put(0, NSEventTypeKeyDown, "\r", 0); TURNS(1); CHECK(pw[0][0] == 0 && leaked[0] == 0 && due[0] == 8);
    // Real keys as before: by the layout, with a dead key, whose event brings no text, and capitals.
    SECRET(); put(0, NSEventTypeKeyDown, "", 14); queue[queued - 1]->flags_ = NSEventModifierFlagOption; put(0, NSEventTypeKeyDown, "e", 14); put(0, NSEventTypeKeyDown, "e", 14);
    put(0, NSEventTypeKeyDown, "Q", 12); queue[queued - 1]->flags_ = NSEventModifierFlagShift; put(0, NSEventTypeKeyDown, " ", 49); TURNS(10);
    CHECK(strcmp(pw[0], "\xC3\xA9" "eQ") == 0 && SEEN(0)[0] == 0);
    // The accent also when the event has it composed; one that waited does not touch a text from a program.
    SECRET(); put(0, NSEventTypeKeyDown, "", 14); queue[queued - 1]->flags_ = NSEventModifierFlagOption; put(0, NSEventTypeKeyDown, "\xC3\xA9", 14); TURNS(4); CHECK(strcmp(pw[0], "\xC3\xA9") == 0);
    SECRET(); put(0, NSEventTypeKeyDown, "", 14); queue[queued - 1]->flags_ = NSEventModifierFlagOption; put(0, NSEventTypeKeyDown, "e", 0); put(0, NSEventTypeKeyDown, "e", 14); TURNS(6); CHECK(strcmp(pw[0], "ee") == 0);
    // A character in two events, a half without its other one, and the private characters: only the lone half is no text.
    #define U(...) put_units(0, (unichar[]){ __VA_ARGS__ }, sizeof((unichar[]){ __VA_ARGS__ }) / sizeof(unichar))
    SECRET(); U('a'); U(0xD83D); U(0xDD11); U('b'); TURNS(8); CHECK(strcmp(pw[0], "a\xF0\x9F\x94\x91" "b") == 0);
    SECRET(); U('a', 0xD83D); U(0xDD11, 'b'); TURNS(4); CHECK(strcmp(pw[0], "a\xF0\x9F\x94\x91" "b") == 0);
    SECRET(); U('a', 0xD83D); U('b'); U(0xDD11); U('c'); U(0xD83D, 0xD83D, 0xDD11); TURNS(8); CHECK(strcmp(pw[0], "abc\xF0\x9F\x94\x91") == 0);
    SECRET(); U(0xF8FF); U(0xE000, 'x', 0xF6FF); put(0, NSEventTypeKeyDown, "\xEF\xA3\xBF", 36); TURNS(6);
    CHECK(strcmp(pw[0], "\xEF\xA3\xBF\xEE\x80\x80x\xEF\x9B\xBF\xEF\xA3\xBF") == 0);
    // Function keys that the shell has no name for bring a sign of AppKit's own.
    SECRET(); U(0xF716); U(0xF747); U('y'); TURNS(6); CHECK(strcmp(pw[0], "y") == 0);
    // A half does not wait for a key, nor for another field.
    SECRET(); U(0xD83D); put(0, NSEventTypeKeyDown, "e", 14); U(0xDD11); TURNS(6); CHECK(strcmp(pw[0], "e") == 0);
    SECRET(); U(0xD83D); put(0, NSEventTypeKeyDown, "", 14); queue[queued - 1]->flags_ = NSEventModifierFlagOption; U(0xDD11); TURNS(6); CHECK(pw[0][0] == 0);
    SECRET(); U(0xD83D); TURNS(2); mac_secure_dead_reset(); U(0xDD11); TURNS(2); CHECK(pw[0][0] == 0);
    // The longest text of one step: a half that waited, and 63 characters of three bytes behind its other one.
    unichar many[64]; char want[256] = "\xF0\x9F\x94\x91"; many[0] = 0xDD11; for (int i = 1; i < 64; i++) { many[i] = 0x20AC; strcat(want, "\xE2\x82\xAC"); }
    SECRET(); U(0xD83D); put_units(0, many, 64); TURNS(5); CHECK(strcmp(pw[0], want) == 0);
    // What the system leaves on the stack when it reads an event's text is overwritten.
    static const unichar WORD[] = { 'z', 'e', 'b', 'r', 'a', 's', 't', 'r', 'i', 'p', 'e' };
    SECRET(); put_units(0, WORD, 11)->spills_ = true; TURNS(2);
    CHECK(left_below(WORD, 11) == 0 && strcmp(pw[0], "zebrastripe") == 0);
    // An arrow types nothing.
    SECRET(); put(0, NSEventTypeKeyDown, "\xEF\x9C\x80", 126); TURNS(2); CHECK(pw[0][0] == 0);
    // With nothing held back the loop sleeps as before.
    fresh(); turn(1); CHECK(slept == 1 && longest > 0.015);
    // The other window has handled a key and is polled second: the next key does not wait for a sleep.
    fresh(); type(1, "\tab"); turn(2); slept = 0; turn(2); CHECK(slept == 0);
    printf("keys: %d checks, %d wrong\n", checks, bad);
    return bad != 0;
}
