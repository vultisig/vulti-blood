// What the Mac shell's own NSTextInputClient methods (cut out of shell_mac.m by cut.py) answer and
// queue: in a plain field, and while a secret field has the focus. Runs over the stand-in in fake/.
#import <Cocoa/Cocoa.h>
#include <math.h>
#include <pthread.h>
#include <string.h>
#include "ui_abi.h"
#include "../ui_ime.h"
#include "../ui_inbox.h"
#if __has_include("../ui_key_hold.h")
#include "../ui_key_hold.h"
#else
typedef struct { bool moving; } UiKeyHold;
#endif

#define INBOX_CAP 256
#define NSUIntegerMax 0xffffffffffffffffUL
typedef NSRange *NSRangePointer;
@interface NSAttributedString : NSObject { @public NSString *_string; }
- (id)initWithString:(NSString *)s;
- (NSString *)string;
@end
@implementation NSAttributedString
- (id)initWithString:(NSString *)s { _string = s; return self; }
- (NSString *)string { return _string; }
@end
@interface NSString (Units)
- (unichar)characterAtIndex:(NSUInteger)i;
@end
@implementation NSString (Units)
- (unichar)characterAtIndex:(NSUInteger)i {
    const uint8_t *b = (const uint8_t *)[self UTF8String];
    size_t n = strlen((const char *)b);
    for (size_t at = 0; at < n;) {
        uint32_t c = ui_utf8_scalar_at(b, n, at), units = c > 0xFFFFu ? 2u : 1u;
        if (i < units) return units == 1u ? (unichar)c : i == 0 ? (unichar)(0xD800u + ((c - 0x10000u) >> 10)) : (unichar)(0xDC00u + ((c - 0x10000u) & 0x3FFu));
        i -= units;
        at += c < 0x80u ? 1u : c < 0x800u ? 2u : c < 0x10000u ? 3u : 4u;
    }
    return 0;
}
@end
@interface Context : NSObject
- (void)discardMarkedText;
@end
@class UiMetalView;
// The fields of the shell that the cut code uses.
typedef struct MacShell {
    pthread_mutex_t mu; pthread_cond_t cv; UiKeyHold key_hold;
    HostEvent inbox[INBOX_CAP]; uint32_t inbox_head, inbox_tail;
    bool headless, queued_resize_synthetic, quit_pending; uint32_t quit_pending_mods; uint64_t quit_pending_ns, last_tick_ns;
    UiImeCursor ime_cursor; char ime_preedit[UI_IME_BUF_CAP]; uint32_t ime_preedit_len, ime_preedit_sel_start, ime_preedit_sel_end;
    UiImeCommitQueue ime_commits; UiImeDoc ime_doc;
    bool ime_handled_key, ime_in_key, ime_had_preedit, ime_key_repeat; float ui_scale;
    __unsafe_unretained UiMetalView *metal_view;
} MacShell;
@interface UiMetalView : NSView
@property (nonatomic, assign) uint64_t shellHandle;
- (Context *)inputContext;
@end
static MacShell sh;
static int discarded, synced;
static struct { bool in_appkit_send; } tl_live_poll;
#define BORROW_SHELL(var, host) MacShell *var = (host) ? &sh : NULL
static uint64_t shell_now_ns(const MacShell *s) { (void)s; return 7u; }
static void post_wakeup_event(void) {}
static void sync_secure_input(NSWindow *w) { (void)w; synced++; }
@implementation Context
- (void)discardMarkedText { discarded++; }
@end
#define CUT_FUNCTIONS
#include "cut.inc"
#undef CUT_FUNCTIONS
@implementation UiMetalView
@synthesize shellHandle;
- (Context *)inputContext { return [Context alloc]; }
#include "cut.inc"
@end

static int bad, checks;
#define CHECK(x) do { checks++; if (!(x)) { printf("ime.m:%d: %s\n", __LINE__, #x); bad++; } } while (0)
#define NONE NSMakeRange(NSNotFound, 0)
static BOOL is(NSRange r, NSUInteger at, NSUInteger n) { return r.location == at && r.length == n; }
static HostEvent next(void) {
    if (sh.inbox_head == sh.inbox_tail) return (HostEvent){0};
    HostEvent e = sh.inbox[sh.inbox_head];
    sh.inbox_head = (sh.inbox_head + 1u) % INBOX_CAP;
    return e;
}
static BOOL committed(const char *want) {
    uint8_t out[UI_IME_BUF_CAP] = {0};
    return blood_ui_ime_commit(1, out, sizeof out) == strlen(want) && memcmp(out, want, strlen(want)) == 0;
}
// Whether `s` lies anywhere in the shell but in the queue of texts for the app.
static BOOL kept(const char *s) {
    static MacShell c;
    memcpy(&c, &sh, sizeof c);
    memset(&c.ime_commits, 0, sizeof c.ime_commits);
    const char *p = (const char *)&c;
    for (size_t i = 0; i + strlen(s) <= sizeof c; i++) if (memcmp(p + i, s, strlen(s)) == 0) return YES;
    return NO;
}
static void cursor(uint32_t active, uint32_t a, uint32_t b) {
    UiImeCursor c = {.x = 40, .y = 30, .w = 2, .h = 18, .active = active, .sel_start = a, .sel_end = b};
    CHECK(blood_ui_set_ime_cursor(1, &c, 1) == 1);
}

int main(void) {
    pthread_mutex_init(&sh.mu, NULL); pthread_cond_init(&sh.cv, NULL);
    sh.ui_scale = 1.0f;
    UiMetalView *v = [UiMetalView alloc];
    v.shellHandle = 1; sh.metal_view = v;
    NSRange got = NONE;

    // A plain field: 東京へ with the caret before へ.
    const char *text = "東京へ";
    ui_ime_doc_set(&sh.ime_doc, (const uint8_t *)text, strlen(text));
    cursor(1, 2, 2);
    CHECK(is([v selectedRange], 2, 0) && is([v markedRange], NSNotFound, 0) && ![v hasMarkedText]);
    CHECK([[[v attributedSubstringForProposedRange:NSMakeRange(0, 9) actualRange:&got] string] isEqualToString:@"東京へ"] && is(got, 0, 3));
    CHECK([v firstRectForCharacterRange:got actualRange:NULL].origin.x == 40);
    [v setMarkedText:@"に" selectedRange:NSMakeRange(1, 0) replacementRange:NONE];
    CHECK([v hasMarkedText] && is([v markedRange], 2, 1) && is([v selectedRange], 3, 0));
    HostEvent e = next();
    CHECK(e.kind == UI_EV_PREEDIT && e.mods == 3);
    [v insertText:@"に" replacementRange:NONE];
    CHECK(next().kind == UI_EV_PREEDIT);
    e = next();
    CHECK(e.kind == UI_EV_COMMIT && e.b == 0x306B && committed("に") && next().kind == 0);
    // An accent picked under a held key replaces the letter before the caret.
    [v insertText:@"é" replacementRange:NSMakeRange(1, 1)];
    e = next();
    CHECK(e.kind == UI_EV_SELECT && e.a == 1 && e.b == 2 && next().kind == UI_EV_COMMIT && committed("é"));

    // The focus goes to a secret field in the middle of a composition. The host still has the text
    // of the field before; nothing of it, of the caret or of the composition is answered.
    [v setMarkedText:@"か" selectedRange:NSMakeRange(1, 0) replacementRange:NONE];
    while (next().kind) {}
    discarded = synced = 0;
    cursor(2, 5, 7);
    CHECK(discarded == 1 && synced == 1);
    got = NSMakeRange(1, 1);
    CHECK(is([v selectedRange], NSNotFound, 0) && is([v markedRange], NSNotFound, 0) && ![v hasMarkedText]);
    CHECK(![v attributedSubstringForProposedRange:NSMakeRange(0, 9) actualRange:&got] && is(got, NSNotFound, 0));
    NSRect r = [v firstRectForCharacterRange:NSMakeRange(0, 1) actualRange:NULL];
    CHECK(r.origin.x == 0 && r.origin.y == 0 && r.size.width == 1 && r.size.height == 16);
    CHECK([v characterIndexForPoint:NSMakePoint(41, 31)] == NSNotFound);
    // Composed text is not taken, nor kept.
    [v setMarkedText:@"hunter2" selectedRange:NSMakeRange(7, 0) replacementRange:NSMakeRange(0, 1)];
    CHECK(next().kind == 0 && ![v hasMarkedText] && is([v selectedRange], NSNotFound, 0) && !kept("hunter2"));
    // Text from the character panel or dictation goes in, at the caret; its event does not say what it is.
    [v insertText:@"hunter2" replacementRange:NSMakeRange(0, 1)];
    e = next();
    CHECK(e.kind == UI_EV_COMMIT && e.a == 7 && e.b == 0 && e.mods == 0 && next().kind == 0);
    CHECK(!kept("hunter2") && committed("hunter2"));
    for (size_t i = 0; i < sizeof sh.ime_commits.slots; i++) if (((const char *)sh.ime_commits.slots)[i] == 'h') { CHECK(!"a taken text stays in the queue"); break; }
    // Back in the plain field the input method is answered again.
    cursor(1, 3, 3);
    CHECK(is([v selectedRange], 3, 0) && synced == 2);
    cursor(0, 0, 0);
    CHECK(is([v selectedRange], NSNotFound, 0) && ![v attributedSubstringForProposedRange:NSMakeRange(0, 9) actualRange:NULL]);
    printf("input method: %d checks, %d wrong\n", checks, bad);
    return bad != 0;
}
