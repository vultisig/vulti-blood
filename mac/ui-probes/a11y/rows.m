// What a11y_mac.m answers for a list of 5,000 rows of which five are built, for a secure field, for
// layout boxes and for actions. The calls are the ones macOS makes.
#import <Cocoa/Cocoa.h>
#include <math.h>
#include <string.h>
#include "ui_abi.h"

@interface NSAccessibilityElement (Asked)
- (NSString *)accessibilityRole;
- (NSString *)accessibilitySubrole;
- (NSString *)accessibilityTitle;
- (NSString *)accessibilityLabel;
- (NSString *)accessibilityHelp;
- (NSString *)accessibilityIdentifier;
- (id)accessibilityValue;
- (id)accessibilityMaxValue;
- (NSInteger)accessibilityIndex;
- (NSInteger)accessibilityRowCount;
- (NSInteger)accessibilityNumberOfCharacters;
- (NSRange)accessibilitySelectedTextRange;
- (NSString *)accessibilitySelectedText;
- (NSArray *)accessibilityRows;
- (NSArray *)accessibilityVisibleRows;
- (NSArray *)accessibilitySelectedRows;
- (NSArray *)accessibilityTabs;
- (NSRect)accessibilityFrame;
- (id)accessibilityParent;
- (id)accessibilityHitTest:(NSPoint)p;
- (BOOL)accessibilityPerformPress;
- (BOOL)isAccessibilitySelected;
- (BOOL)isAccessibilityFocused;
- (BOOL)accessibilityPerformIncrement;
- (BOOL)accessibilityPerformDecrement;
- (BOOL)accessibilityPerformShowMenu;
- (void)setAccessibilityFocused:(BOOL)f;
- (void)setAccessibilitySelectedTextRange:(NSRange)r;
@end

static int bad, checks;
#define CHECK(x) do { checks++; if (!(x)) { printf("rows.m:%d: %s\n", __LINE__, #x); bad++; } } while (0)
static uint32_t last_action; static uint64_t last_id; static int asked;
static void act(void *c, uint32_t a, uint64_t id) { (void)c; last_action = a; last_id = id; asked++; }
static BOOL eq(NSString *a, const char *b) { return a && strcmp([a UTF8String], b) == 0; }

static const char txt[] = "BankPasswordhunter2Opens itLoginTab";
#define BANK .label_at = 0, .label_len = 4
#define PASSWORD .label_at = 4, .label_len = 8
#define HUNTER .value_at = 12, .value_len = 7
#define HELP .help_at = 19, .help_len = 8
#define LOGIN .label_at = 27, .label_len = 5
#define TAB .label_at = 32, .label_len = 3
static bool put(UiMacA11y *ax, const UiA11yNode *n, uint64_t c, const uint64_t *gone, uint64_t g) {
    return ui_mac_a11y_update(ax, n, c, gone, g, (const uint8_t *)txt, sizeof txt - 1, 0, false);
}
static UiA11yNode row(uint32_t pos, float y) {
    return (UiA11yNode){.id = 1000 + pos, .parent = 2, .role = UI_A11Y_ROLE_LIST_ITEM, .y = y, .w = 300, .h = 20,
        .pos_in_set = pos, .set_size = 5000, BANK, .actions = UI_A11Y_CAN_SHOW_MENU};
}

static void rows(void) {
    NSView *view = [NSView alloc];
    view.window = [NSWindow alloc];
    UiMacA11y *ax = ui_mac_a11y_create(view, act, NULL);
    UiA11yNode t[8] = {{.id = 1, .role = UI_A11Y_ROLE_GROUP, .w = 300, .h = 100}, {.id = 2, .parent = 1, .role = UI_A11Y_ROLE_LIST, .w = 300, .h = 100}};
    for (uint32_t i = 0; i < 5; i++) t[2 + i] = row(1 + i, 20.0f * (float)i);
    CHECK(put(ax, t, 7, NULL, 0));
    NSArray *roots = ui_mac_a11y_shown_roots(ax);
    CHECK(roots.count == 1);                                // the box around the list is not there
    NSAccessibilityElement *list = roots[0];
    CHECK(eq([list accessibilityRole], "AXList") && [list accessibilityRowCount] == 5000);
    CHECK([list accessibilityParent] == view);
    CHECK([list accessibilityVisibleRows].count == 5);
    NSArray *all = [list accessibilityRows];
    CHECK(all.count == 5000 && [list accessibilityChildren].count == 5000);
    CHECK([[list accessibilityRows] lastObject] == [all lastObject]);  // the same objects every time
    BOOL in_order = YES;
    for (NSUInteger i = 0; i < all.count; i++) if ([(NSAccessibilityElement *)all[i] accessibilityIndex] != (NSInteger)i) in_order = NO;
    CHECK(in_order);
    NSAccessibilityElement *far = all[4000], *near = all[2];
    CHECK(eq([near accessibilityLabel], "Bank") && ![far accessibilityLabel]);
    CHECK(eq([far accessibilityRole], "AXRow") && [far accessibilityParent] == list);
    CHECK([far accessibilityFrame].origin.y == 80000 && [far accessibilityFrame].size.height == 20);
    // Nothing but scrolling can be asked of a row that is not there.
    asked = 0;
    CHECK(![far accessibilityPerformPress] && ![far accessibilityPerformShowMenu] && asked == 0);
    CHECK([[far accessibilityActionNames] containsObject:@"AXScrollToVisible"]);
    [far accessibilityPerformAction:@"AXScrollToVisible"];
    CHECK(asked == 1 && last_id == 2 && last_action == (UI_A11Y_ACT_REVEAL_ROW | (4000u << 8)));
    [far setAccessibilityFocused:YES];
    CHECK(asked == 2 && last_id == 2);
    [near accessibilityPerformAction:@"AXScrollToVisible"];
    CHECK(asked == 3 && last_id == 1003 && last_action == UI_A11Y_ACT_REVEAL);
    CHECK([near accessibilityPerformShowMenu] && last_action == UI_A11Y_ACT_SHOW_MENU);

    // The app scrolls: the first five go, 3,999 to 4,003 come. The reader's object is that row now.
    uint64_t gone[5]; UiA11yNode came[5];
    for (uint32_t i = 0; i < 5; i++) { gone[i] = 1001 + i; came[i] = row(3999 + i, 20.0f * (float)i); }
    CHECK(put(ax, came, 5, gone, 5));
    NSArray *now = [list accessibilityRows];
    CHECK(now.count == 5000 && now[4000] == far && now[2] == near);
    CHECK(eq([far accessibilityLabel], "Bank") && [far accessibilityFrame].origin.y == 40);
    CHECK([far accessibilityPerformPress] && last_id == 5001 - 1 + 1 && last_action == UI_A11Y_ACT_PRESS);
    CHECK(![near accessibilityLabel] && ![near accessibilityPerformPress]);  // no stale name, no press
    CHECK([near accessibilityFrame].origin.y == -(3999 - 3) * 20.0);
    in_order = YES;
    for (NSUInteger i = 0; i < now.count; i++) if ([(NSAccessibilityElement *)now[i] accessibilityIndex] != (NSInteger)i) in_order = NO;
    CHECK(in_order);
    CHECK(ui_mac_a11y_node_count(ax) == 7);                 // stand-ins are not nodes

    // A filter leaves three rows: no stand-in outlives the count.
    for (uint32_t i = 0; i < 5; i++) gone[i] = 1000 + 3999 + i;
    UiA11yNode few[3];
    for (uint32_t i = 0; i < 3; i++) { few[i] = row(1 + i, 20.0f * (float)i); few[i].set_size = 3; }
    CHECK(put(ax, few, 3, gone, 5));
    CHECK([list accessibilityRows].count == 3 && [[list accessibilityRows] objectAtIndexedSubscript:2] == near);
    CHECK(eq([near accessibilityLabel], "Bank"));

    // The list goes, with its rows in the same update.
    uint64_t end[] = {2, 1001, 1002, 1003};
    CHECK(put(ax, NULL, 0, end, 4));
    asked = 0;
    [far accessibilityPerformAction:@"AXScrollToVisible"];
    [near accessibilityPerformAction:@"AXScrollToVisible"];
    CHECK(asked == 0 && ![far accessibilityParent] && [list accessibilityRows].count == 0);
    ui_mac_a11y_destroy(ax);
}

static void fields(void) {
    UiMacA11y *ax = ui_mac_a11y_create(NULL, act, NULL);
    UiA11yNode t[] = {
        {.id = 1, .role = UI_A11Y_ROLE_GROUP, .w = 100, .h = 100},
        {.id = 2, .parent = 1, .role = UI_A11Y_ROLE_GROUP, .w = 100, .h = 100},
        // A broken sender: a value for a secure field.
        {.id = 3, .parent = 2, .role = UI_A11Y_ROLE_SECURE_FIELD, .w = 100, .h = 20, PASSWORD, HUNTER},
        {.id = 4, .parent = 2, .role = UI_A11Y_ROLE_LINK, .y = 20, .w = 100, .h = 20, BANK, HELP},
        {.id = 5, .parent = 2, .role = UI_A11Y_ROLE_SLIDER, .y = 40, .w = 100, .h = 20, BANK, .range_now = 20, .range_min = 8, .range_max = 64,
            .actions = UI_A11Y_CAN_INCREMENT | UI_A11Y_CAN_DECREMENT, .tag_at = 32, .tag_len = 3},
        {.id = 6, .parent = 1, .role = UI_A11Y_ROLE_HEADING, .level = 2, LOGIN},
        {.id = 7, .parent = 1, .role = UI_A11Y_ROLE_TAB_LIST},
        {.id = 8, .parent = 7, .role = UI_A11Y_ROLE_GROUP},
        {.id = 9, .parent = 8, .role = UI_A11Y_ROLE_TAB, .flags = UI_A11Y_FLAG_SELECTED, TAB},
        {.id = 10, .parent = 7, .role = UI_A11Y_ROLE_TAB, .flags = UI_A11Y_FLAG_DISABLED, TAB},
    };
    CHECK(put(ax, t, 10, NULL, 0));
    NSArray *r = ui_mac_a11y_shown_roots(ax);
    CHECK(r.count == 5);
    NSAccessibilityElement *pass = r[0], *link = r[1], *slider = r[2], *head = r[3], *tabs = r[4];
    CHECK(eq([pass accessibilitySubrole], "AXSecureTextField") && eq([pass accessibilityLabel], "Password"));
    CHECK(![pass accessibilityValue] && [pass accessibilityNumberOfCharacters] == 0 && ![pass accessibilitySelectedText]);
    CHECK(eq([link accessibilityTitle], "Bank") && eq([link accessibilityHelp], "Opens it") && [link accessibilityPerformPress]);
    // At 1.6 times the size the frames follow, and so does the point.
    ui_mac_a11y_set_ui_scale(ax, 1.6f);
    CHECK(fabs([link accessibilityFrame].origin.y - 32) < 0.001 && fabs([link accessibilityFrame].size.height - 32) < 0.001);
    CHECK([(NSAccessibilityElement *)(id)ui_mac_a11y_hit_test(ax, 50, 40) accessibilityTitle] == [link accessibilityTitle]);
    ui_mac_a11y_set_ui_scale(ax, 1.0f);
    CHECK([[slider accessibilityValue] doubleValue] == 20 && [[slider accessibilityMaxValue] doubleValue] == 64);
    asked = 0;
    CHECK([slider accessibilityPerformIncrement] && last_action == UI_A11Y_ACT_INCREMENT);
    CHECK([slider accessibilityPerformDecrement] && last_action == UI_A11Y_ACT_DECREMENT && asked == 2);
    CHECK(![slider accessibilityPerformPress] && ![slider accessibilityPerformShowMenu] && ![link accessibilityPerformIncrement] && asked == 2);
    CHECK(![slider isAccessibilitySelectorAllowed:@selector(accessibilityPerformPress)] && [slider isAccessibilitySelectorAllowed:@selector(accessibilityPerformIncrement)]);
    CHECK(eq([head accessibilityRole], "AXHeading") && eq([head accessibilityTitle], "Login") && [[head accessibilityValue] doubleValue] == 2);
    CHECK(eq([slider accessibilityIdentifier], "Tab") && ![link accessibilityIdentifier]);
    CHECK([tabs accessibilityTabs].count == 2);
    NSAccessibilityElement *t1 = [tabs accessibilityTabs][0], *t2 = [tabs accessibilityTabs][1];
    CHECK([[t1 accessibilityValue] doubleValue] == 1 && [[t2 accessibilityValue] doubleValue] == 0 && [t1 accessibilityParent] == tabs);
    CHECK([t1 accessibilityPerformPress] && ![t2 accessibilityPerformPress]);
    // The point under the link is the link, not the box around it.
    CHECK([(NSAccessibilityElement *)(id)ui_mac_a11y_hit_test(ax, 50, 30) accessibilityTitle] == [link accessibilityTitle]);
    ui_mac_a11y_destroy(ax);
}

// Upstream's own checks of this file, taken from smoke_mac.m of the same checkout.
#include "upstream.inc"

static void named(void) {
    UiMacA11y *ax = ui_mac_a11y_create(NULL, act, NULL);
    UiA11yNode t[] = {
        {.id = 1, .role = UI_A11Y_ROLE_BUTTON, .w = 100, .h = 40, LOGIN},
        {.id = 2, .parent = 1, .role = UI_A11Y_ROLE_GROUP, .w = 100, .h = 40},
        {.id = 3, .parent = 2, .role = UI_A11Y_ROLE_LABEL, .w = 100, .h = 20, LOGIN},
        {.id = 4, .parent = 2, .role = UI_A11Y_ROLE_BUTTON, .y = 20, .w = 100, .h = 20, BANK},
        {.id = 5, .role = UI_A11Y_ROLE_DIALOG, .y = 40, .w = 100, .h = 20, BANK},
        {.id = 6, .parent = 5, .role = UI_A11Y_ROLE_LABEL, .w = 100, .h = 20, LOGIN},
    };
    CHECK(put(ax, t, 6, NULL, 0));
    NSArray *r = ui_mac_a11y_shown_roots(ax);
    NSAccessibilityElement *button = r[0], *dialog = r[1];
    CHECK([button accessibilityChildren].count == 1 && eq([[button accessibilityChildren][0] accessibilityTitle], "Bank"));
    CHECK([dialog accessibilityChildren].count == 1);
    // Where the button's own text is, the button is found.
    CHECK((id)ui_mac_a11y_hit_test(ax, 50, 10) == button);
    ui_mac_a11y_destroy(ax);
}

static NSView *native;
static void *slot_view(void *c, uint32_t slot) { (void)c; return slot == 3 ? native : NULL; }
static void embedded(void) {
    UiMacA11y *ax = ui_mac_a11y_create(NULL, act, NULL);
    native = [NSView alloc];
    ui_mac_a11y_set_embed(ax, slot_view, NULL);
    UiA11yNode t[] = {
        {.id = 1, .role = UI_A11Y_ROLE_LABEL, LOGIN},
        {.id = 2, .role = UI_A11Y_ROLE_EMBED, .level = 4},
        {.id = 3, .role = UI_A11Y_ROLE_EMBED, .level = 6},
        {.id = 4, .role = UI_A11Y_ROLE_LABEL, BANK},
    };
    CHECK(put(ax, t, 4, NULL, 0));
    NSArray *r = ui_mac_a11y_shown_roots(ax);
    CHECK(r.count == 4);
    NSArray *in = [(NSAccessibilityElement *)r[1] accessibilityChildren];
    CHECK(in.count == 1 && in[0] == (id)native && g_view_parent == r[1]);  // between the two texts
    CHECK([(NSAccessibilityElement *)r[2] accessibilityChildren].count == 0);
    ui_mac_a11y_destroy(ax);
}

#ifdef UI_A11Y_FLAG_SECURE
static void shown_secret(void) {
    UiMacA11y *ax = ui_mac_a11y_create(NULL, act, NULL);
    UiA11yNode t[] = {
        {.id = 1, .role = UI_A11Y_ROLE_LABEL, .flags = UI_A11Y_FLAG_SECURE, PASSWORD},          // not to be spoken
        {.id = 2, .role = UI_A11Y_ROLE_LABEL, .flags = UI_A11Y_FLAG_SECURE, PASSWORD, HUNTER},  // the app said so
        {.id = 3, .role = UI_A11Y_ROLE_SECURE_FIELD, .flags = UI_A11Y_FLAG_SECURE, PASSWORD, HUNTER},
    };
    CHECK(put(ax, t, 3, NULL, 0));
    NSArray *r = ui_mac_a11y_shown_roots(ax);
    NSAccessibilityElement *quiet = r[0], *said = r[1], *field = r[2];
    CHECK(eq([quiet accessibilityValue], "Password") && ![quiet accessibilityTitle] && [quiet accessibilityNumberOfCharacters] == 0);
    CHECK(eq([said accessibilityValue], "hunter2") && eq([said accessibilityLabel], "Password"));
    CHECK(![field accessibilityValue] && [field accessibilityNumberOfCharacters] == 0 && ![field accessibilitySelectedText]);
    t[1].value_len = 0;
    CHECK(put(ax, &t[1], 1, NULL, 0) && eq([said accessibilityValue], "Password"));
    t[1].value_len = 7;
    uint64_t gone = 2;
    CHECK(put(ax, &t[1], 1, NULL, 0) && put(ax, NULL, 0, &gone, 1) && !eq([said accessibilityValue], "hunter2"));
    ui_mac_a11y_destroy(ax);
}
#endif

#ifdef HAS_CARET
static void caret(void) {
    NSView *view = [NSView alloc];
    view.window = [NSWindow alloc];
    UiMacA11y *ax = ui_mac_a11y_create(view, act, NULL);
    UiA11yNode t[] = {
        {.id = 1, .role = UI_A11Y_ROLE_TEXT_FIELD, BANK},
        {.id = 2, .role = UI_A11Y_ROLE_SECURE_FIELD, .flags = UI_A11Y_FLAG_SECURE, PASSWORD},
        {.id = 3, .role = UI_A11Y_ROLE_BUTTON, LOGIN},
    };
    for (uint64_t on = 0; on <= 3; on++) {
        CHECK(ui_mac_a11y_update(ax, t, 3, NULL, 0, (const uint8_t *)txt, sizeof txt - 1, on, true));
        unsigned was = g_posted;
        CHECK(ui_mac_a11y_caret_moved(ax) == (on == 1) && g_posted - was == (on == 1));  // the plain field alone
    }
    ui_mac_a11y_destroy(ax);
}
#endif

#ifdef UI_A11Y_ACT_CARET
// The caret of an editor of many lines: places count in all of its text.
static void area_caret(void) {
    UiMacA11y *ax = ui_mac_a11y_create(NULL, act, NULL);
    UiA11yNode t[] = {{.id = 1, .role = UI_A11Y_ROLE_TEXT_FIELD, BANK}, {.id = 2, .role = UI_A11Y_ROLE_SECURE_FIELD, .flags = UI_A11Y_FLAG_SECURE, PASSWORD}};
    CHECK(ui_mac_a11y_update(ax, t, 2, NULL, 0, (const uint8_t *)txt, sizeof txt - 1, 1, true));
    NSAccessibilityElement *note = [ui_mac_a11y_shown_roots(ax) objectAtIndexedSubscript:0], *pass = [ui_mac_a11y_shown_roots(ax) objectAtIndexedSubscript:1];
    enum { LONG = 5000 };
    static uint8_t m[32 + LONG];
    uint32_t head[8] = {1, 0, 0, UINT32_MAX, LONG, 0, 0, 0};
    memcpy(m, head, 32); memset(m + 32, 'x', LONG);
    CHECK(ui_mac_a11y_text_area(ax, m, sizeof m));
    asked = 0;
    [note setAccessibilitySelectedTextRange:NSMakeRange(4500, 20)];
    CHECK(asked == 2 && last_id == 1 && last_action == (UI_A11Y_ACT_SELECT_TO | (4520u << 8)));  // it has the focus
    [note setAccessibilitySelectedTextRange:NSMakeRange(5000, 0)];
    CHECK(asked == 3 && last_action == (UI_A11Y_ACT_CARET | (5000u << 8)));
    // A sheet takes the node away; once it is back with its text, also an empty one, it is a text area again.
    uint64_t away = 1;
    for (uint32_t len = 0; len <= LONG; len += LONG) {
        CHECK(eq([note accessibilityRole], "AXTextArea") && ui_mac_a11y_update(ax, NULL, 0, &away, 1, NULL, 0, 0, false));
        CHECK(ui_mac_a11y_update(ax, t, 2, NULL, 0, (const uint8_t *)txt, sizeof txt - 1, 0, false));
        head[4] = len; memcpy(m, head, 32);
        CHECK(ui_mac_a11y_text_area(ax, m, 32 + len));
        for (NSAccessibilityElement *e in (NSArray *)ui_mac_a11y_shown_roots(ax)) if (e != pass) note = e;
        CHECK(eq([note accessibilityRole], "AXTextArea") && [note accessibilityNumberOfCharacters] == (NSInteger)len);
    }
    head[0] = 2; head[4] = LONG; memcpy(m, head, 32);
    CHECK(!ui_mac_a11y_text_area(ax, m, sizeof m));
    [pass setAccessibilitySelectedTextRange:NSMakeRange(0, 0)];
    CHECK(asked == 3 && ![pass isAccessibilitySelectorAllowed:@selector(setAccessibilitySelectedTextRange:)]);
    ui_mac_a11y_destroy(ax);
}
#endif

// A sheet with the focus goes, and nothing has it after: the reader is told that it is on the window's view,
// not left on an element that is gone, and it finds what was under the sheet.
static void focus_gone(void) {
    NSView *view = [NSView alloc];
    view.window = [NSWindow alloc];
    UiMacA11y *ax = ui_mac_a11y_create(view, act, NULL);
    UiA11yNode sheet = {.id = 2, .role = UI_A11Y_ROLE_SECURE_FIELD, .flags = UI_A11Y_FLAG_SECURE, PASSWORD}, under = {.id = 3, .role = UI_A11Y_ROLE_BUTTON, LOGIN};
    CHECK(ui_mac_a11y_update(ax, &sheet, 1, NULL, 0, (const uint8_t *)txt, sizeof txt - 1, 2, true));
    CHECK(g_focus_told != nil && g_focus_told != view && g_focus_told == (__bridge id)ui_mac_a11y_focused_element(ax));
    uint64_t gone = 2;
    CHECK(ui_mac_a11y_update(ax, &under, 1, &gone, 1, (const uint8_t *)txt, sizeof txt - 1, 0, true));
    CHECK(g_focus_told == view && ui_mac_a11y_focused_element(ax) == NULL);
    CHECK([(NSArray *)ui_mac_a11y_shown_roots(ax) count] == 1 && eq([[(NSArray *)ui_mac_a11y_shown_roots(ax) objectAtIndexedSubscript:0] accessibilityRole], "AXButton"));
    ui_mac_a11y_destroy(ax);
}

int main(void) {
    focus_gone();
#ifdef UI_A11Y_ACT_CARET
    area_caret();
#endif
#ifdef HAS_CARET
    caret();
#endif
#ifdef UI_A11Y_FLAG_SECURE
    shown_secret();
#endif
    embedded();
    named();
    CHECK(verify_a11y_headless());
    rows();
    fields();
    printf("%d checks, %d wrong\n", checks, bad);
    return bad != 0;
}
