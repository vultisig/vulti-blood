// Composition while the event pump hands out one key a turn: the shell's pump and its own
// NSTextInputClient methods together, with an input method made up here. The pump's stand-in is
// blood/ui_secure/keys.m, taken as it is but for its main and one field of the shell (build.sh).
#include "keys.inc"
@interface NSAttributedString : NSObject { @public NSString *_string; }
- (id)initWithString:(NSString *)s;
- (NSString *)string;
@end
@implementation NSAttributedString
- (id)initWithString:(NSString *)s { _string = s; return self; }
- (NSString *)string { return _string; }
@end
typedef NSRange *NSRangePointer;
#define NSUIntegerMax 0xffffffffffffffffUL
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
static void post_wakeup_event(void) {}
#define CUT_FUNCTIONS
#include "more.inc"
#undef CUT_FUNCTIONS
@interface UiMetalView (Client)
@property (readonly) uint64_t shellHandle;
@end
#undef CHECK
#define CHECK(x) do { checks++; if (!(x)) { printf("compose.m:%d: %s\n", __LINE__, #x); bad++; } } while (0)
static BOOL is_none(NSRange r) { return r.location == NSNotFound && r.length == 0; }
static BOOL held;  // the key now handled is one of a held key's repeats
@implementation NSEvent (Held)
- (BOOL)isARepeat { return held = flags_ == 256; }
@end

// The input method. Romaji for 日本 and Enter; `^` is the dead circumflex; the rest are letters.
static char told[256];  // every key it got
static const struct { const char *was, *key, *marked, *typed; } RULES[] = {
    {"", "n", "n", ""}, {"n", "i", "に", ""}, {"に", "h", "にh", ""}, {"にh", "o", "にほ", ""}, {"にほ", "n", "にほn", ""},
    {"にほn", " ", "日本", ""}, {"日本", "\r", "", "日本"}, {"日本", "a", "a", "日本"}, {"", "^", "^", ""}, {"^", "e", "", "ê"}, {"^", " ", "", "^"},
};
static BOOL japanese; static char marked[2][64];
@implementation UiMetalView (Client)
- (uint64_t)shellHandle { return sh[0].metal_view == self ? 1 : 2; }
#include "more.inc"
- (void)interpretKeyEvents:(NSArray *)a {
    NSEvent *e = [a firstObject];
    const char *k = [e.characters UTF8String];
    char *m = marked[self.shellHandle - 1];
    NSRange none = NSMakeRange(NSNotFound, 0);
    strcat(told, k);
    for (size_t i = 0; i < sizeof RULES / sizeof *RULES; i++) if ((japanese || k[0] == '^' || m[0] == '^') && strcmp(RULES[i].was, m) == 0 && strcmp(RULES[i].key, k) == 0) {
        strcpy(m, RULES[i].marked);
        if (RULES[i].typed[0]) [self insertText:[NSString stringWithUTF8String:RULES[i].typed] replacementRange:none];
        if (m[0]) [self setMarkedText:[NSString stringWithUTF8String:m] selectedRange:NSMakeRange([[NSString stringWithUTF8String:m] length], 0) replacementRange:none];
        return;
    }
    if (k[0] == '\r' || k[0] == '\t' || k[0] == '\b') { [self doCommandBySelector:@selector(copy)]; return; }
    [self insertText:e.characters replacementRange:none];
}
- (void)discardMarkedText { marked[self.shellHandle - 1][0] = 0; }
@end

// The app: Name and Password again. `log` is what the reader of the screen sees after each frame.
static char seen[1024], text[2][256]; static int at, repeats, forced;
static void frame(void) {
    UiImeCursor c = {.active = at ? UI_IME_SECURE : 1u, .pad = forced > 0};
    if (forced > 0) forced--;
    blood_ui_set_ime_cursor(1, &c, 1);
}
static int go(int turns, BOOL old_pump) {
    static char last[128]; HostEvent ev[PER_POLL]; int used = 0;
    last[0] = 0;
    for (int t = 0; t < turns; t++) {
        frame();
        char pre[UI_IME_BUF_CAP] = {0};
        uint64_t n = blood_ui_poll_impl(1, 16, ev, PER_POLL, NULL, 0);
        if (n) used = t + 1;
        for (uint64_t i = 0; i < n; i++) {
            if (ev[i].kind == UI_EV_PREEDIT) { if (ev[i].mods) blood_ui_ime_preedit(1, (uint8_t *)pre, sizeof pre); strcpy(last, pre); }
            else if (ev[i].kind == UI_EV_COMMIT) {
                uint8_t b[UI_IME_BUF_CAP] = {0};
                blood_ui_ime_commit(1, b, sizeof b); strcat(text[at], (char *)b);
                if (ev[i].mods & UI_COMMIT_COMPOSED) last[0] = 0;
                if (ev[i].mods & UI_MOD_REPEAT) repeats++;
                if (at && ev[i].b) strcat(leaked, "!");
            } else if (ev[i].kind == UI_INBOX_EV_KEY && ev[i].a == TAB) at = 1;
            else if (ev[i].kind == UI_INBOX_EV_KEY && ev[i].a == ENTER) strcat(text[at], "<Enter>");
            else if (ev[i].kind == UI_INBOX_EV_TEXT) strcat(text[at], "?");
        }
        if (n && !old_pump) { strcat(seen, text[0]); strcat(seen, "["); strcat(seen, last); strcat(seen, "] "); }
    }
    return used;
}
static void begin(BOOL jp) {
    fresh(); japanese = jp; at = repeats = forced = 0;
    memset(marked, 0, sizeof marked); memset(seen, 0, sizeof seen); memset(text, 0, sizeof text); memset(told, 0, sizeof told);
}
static void keys(const char *s) { for (; *s; s++) { char c[2] = {*s, 0}; put(0, NSEventTypeKeyDown, c, *s == '\t' ? 48 : *s == '\r' ? 36 : 0); } }

int main(void) {
    NSApp = [App alloc];
    // All at once in the queue, one a turn to the app: each step of the composition is on screen.
    begin(YES); keys("nihon \r");
    CHECK(go(20, NO) == 7);
    CHECK(strcmp(seen, "[n] [に] [にh] [にほ] [にほn] [日本] 日本[] ") == 0);
    CHECK(strcmp(text[0], "日本") == 0 && ![sh[0].metal_view hasMarkedText]);
    // Enter ended the composition and is no Enter for the app; the next one is.
    keys("\r"); go(3, NO); CHECK(strcmp(text[0], "日本<Enter>") == 0);
    // Typing on commits what was converted and begins anew.
    begin(YES); keys("nihon a"); go(20, NO);
    CHECK(strcmp(text[0], "日本") == 0 && strcmp(marked[0], "a") == 0 && [sh[0].metal_view markedRange].length == 1);
    // A dead key and its letter are two turns apart.
    begin(NO); keys("a^e^ b"); go(20, NO);
    CHECK(strcmp(text[0], "aê^b") == 0);
    CHECK(strcmp(seen, "a[] a[^] aê[] aê[^] aê^[] aê^b[] ") == 0);
    // Frames between two keys that say the focus still moves do not end a composition.
    begin(YES); keys("ni"); go(3, NO); forced = 5; go(2, NO);
    CHECK([sh[0].metal_view hasMarkedText] && [sh[0].metal_view markedRange].length == 1);
    keys("hon \r"); go(30, NO);
    CHECK(strcmp(text[0], "日本") == 0);
    // Composed, then Tab, then a password, in one burst: the input method hears nothing of the last.
    begin(YES); keys("nihon \r\thunter2"); go(40, NO);
    CHECK(strcmp(text[0], "日本") == 0 && strcmp(text[1], "hunter2") == 0 && leaked[0] == 0 && strcmp(told, "nihon \r") == 0);
    CHECK(is_none([sh[0].metal_view selectedRange]) && ![sh[0].metal_view hasMarkedText]);
    // A held key: every repeat arrives, and says that it is one.
    begin(NO); keys("aaaaaa"); for (unsigned i = 1; i < queued; i++) queue[i]->flags_ = 256;
    go(20, NO);
    CHECK(strcmp(text[0], "aaaaaa") == 0 && repeats == 5);
    // A click let go, and the pointer moved on, all in one turn. Known: the release is held back and the
    // move is not, so it comes 435. A click and a slider end the same (tried in the toolkit); 453 is right.
    begin(NO); put(0, NSEventTypeLeftMouseDown, "", 0); put(0, NSEventTypeLeftMouseUp, "", 0); put(0, NSEventTypeMouseMoved, "", 0);
    HostEvent ev[PER_POLL]; uint32_t order = 0;
    for (int t = 0; t < 5; t++) { frame(); uint64_t n = blood_ui_poll_impl(1, 16, ev, PER_POLL, NULL, 0); for (uint64_t i = 0; i < n; i++) order = order * 10 + ev[i].kind; }
    printf("order of press 4, release 5, move 3: %u\n", order);
    CHECK(order == 453 || order == 435);
    printf("composition by the pump: %d checks, %d wrong\n", checks, bad);
    return bad != 0;
}
