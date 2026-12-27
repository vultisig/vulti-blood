// What a11y_mac.m tells of an editor of many lines, on Linux, over the stand-in for AppKit of mac/ui-probes/a11y. Built by
// `linux.sh ax`; `free` is wrapped, to see that no block with a piece of the text goes back unwiped.
#include "ax_area_fake.h"
#include <malloc.h>
#include <stdlib.h>
#include <string.h>
#include "ui_abi.h"

@interface NSAccessibilityElement (Asked)
- (NSString *)accessibilityRole;
- (NSString *)accessibilityLabel;
- (NSString *)accessibilitySelectedText;
- (id)accessibilityValue;
- (NSInteger)accessibilityNumberOfCharacters;
- (NSInteger)accessibilityInsertionPointLineNumber;
- (NSInteger)accessibilityLineForIndex:(NSInteger)i;
- (NSRange)accessibilityRangeForLine:(NSInteger)l;
- (NSRange)accessibilitySelectedTextRange;
- (NSRange)accessibilityVisibleCharacterRange;
- (NSRange)accessibilityRangeForPosition:(NSPoint)p;
- (NSRect)accessibilityFrameForRange:(NSRange)r;
- (NSString *)accessibilityStringForRange:(NSRange)r;
- (NSAttributedString *)accessibilityAttributedStringForRange:(NSRange)r;
@end

static int bad, checks, freed_dirty, watching;
#define CHECK(x) do { checks++; if (!(x)) { printf("ax_area.m:%d: %s\n", __LINE__, #x); bad++; } } while (0)
static void act(void *c, uint32_t a, uint64_t id) { (void)c; (void)a; (void)id; }
static BOOL eq(NSString *a, const char *b) { return a && strcmp([a UTF8String], b) == 0; }
static BOOL at(NSRange r, NSUInteger from, NSUInteger len) { return r.location == from && r.length == len; }

void __real_free(void *p);
void __wrap_free(void *p);
void __wrap_free(void *p) {
    if (p && watching && malloc_usable_size(p) >= 200u && memmem(p, malloc_usable_size(p), "zebra", 5)) freed_dirty++;
    __real_free(p);
}

static uint8_t m[4096];
static size_t n;
static void u(uint32_t v) { memcpy(m + n, &v, 4); n += 4; }
static void f(float v) { memcpy(m + n, &v, 4); n += 4; }
// `text` in place of `gone` bytes at `at`; the first line has two rows, the second is out of view.
static bool put(UiMacA11y *ax, uint32_t id, uint32_t a, uint32_t gone, const char *text, uint32_t from, uint32_t to) {
    n = 0; u(id); u(0); u(a); u(gone); u((uint32_t)strlen(text)); u(from); u(to); u(2);
    u(0); u(6); f(10); f(20); for (int i = 0; i <= 6; i++) f(5.0f + 10.0f * (float)i);
    u(6); u(4); f(30); f(20); for (int i = 0; i <= 4; i++) f(5.0f + 10.0f * (float)i);
    memcpy(m + n, text, strlen(text)); n += strlen(text);
    return ui_mac_a11y_text_area(ax, m, n);
}

int main(void) {
    UiMacA11y *ax = ui_mac_a11y_create(NULL, act, NULL);
    UiA11yNode nodes[] = {
        {.id = 1, .role = UI_A11Y_ROLE_GROUP, .w = 100, .h = 100, .label_len = 4},
        {.id = 2, .parent = 1, .role = UI_A11Y_ROLE_TEXT_FIELD, .w = 100, .h = 80, .label_len = 4},
        {.id = 3, .parent = 1, .role = UI_A11Y_ROLE_SECURE_FIELD, .flags = UI_A11Y_FLAG_SECURE, .y = 80, .w = 100, .h = 20, .label_len = 4},
        {.id = 4, .parent = 1, .role = UI_A11Y_ROLE_TEXT_FIELD, .y = 80, .w = 100, .h = 20, .label_len = 4, .value_at = 4, .value_len = 3},
    };
    CHECK(ui_mac_a11y_update(ax, nodes, 4, NULL, 0, (const uint8_t *)"Noteabc", 7, 2, true));
    NSArray *kids = [((NSArray *)ui_mac_a11y_shown_roots(ax))[0] accessibilityChildren];
    NSAccessibilityElement *e = kids[0], *secure = kids[1], *plain = kids[2];
    CHECK(eq([e accessibilityRole], "AXTextField") && ![e isAccessibilitySelectorAllowed:@selector(accessibilityLineForIndex:)]);
    // Two rows of "**one two\n", then "zebra", which is out of view.
    CHECK(put(ax, 2, 0, UINT32_MAX, "**one two\nzebra", 6, 9));
    CHECK(eq([e accessibilityRole], "AXTextArea") && eq([e accessibilityLabel], "Note") && eq([e accessibilityValue], "**one two\nzebra"));
    CHECK([e accessibilityNumberOfCharacters] == 15 && at([e accessibilitySelectedTextRange], 6, 3) && eq([e accessibilitySelectedText], "two"));
    CHECK([e accessibilityLineForIndex:5] == 0 && [e accessibilityLineForIndex:6] == 1 && [e accessibilityLineForIndex:12] == 2 && [e accessibilityLineForIndex:99] == 2);
    CHECK(at([e accessibilityRangeForLine:0], 0, 6) && at([e accessibilityRangeForLine:1], 6, 4) && at([e accessibilityRangeForLine:2], 10, 5));
    CHECK([e accessibilityRangeForLine:3].location == NSNotFound && [e accessibilityRangeForLine:-1].location == NSNotFound && [e accessibilityInsertionPointLineNumber] == 1);
    CHECK(eq([e accessibilityStringForRange:NSMakeRange(10, 99)], "zebra") && ![e accessibilityStringForRange:NSMakeRange(99, 1)]);
    CHECK(eq([[e accessibilityAttributedStringForRange:NSMakeRange(2, 3)] string], "one"));
    NSRect r = [e accessibilityFrameForRange:NSMakeRange(7, 2)];
    CHECK(r.origin.x == 15 && r.origin.y == 30 && r.size.width == 20 && r.size.height == 20);
    // Out of view: the editor's own.
    r = [e accessibilityFrameForRange:NSMakeRange(10, 5)];
    CHECK(r.origin.x == 0 && r.origin.y == 0 && r.size.width == 100 && r.size.height == 80);
    CHECK(at([e accessibilityRangeForPosition:NSMakePoint(16, 40)], 7, 1) && [e accessibilityRangeForPosition:NSMakePoint(16, 70)].location == NSNotFound);
    CHECK(at([e accessibilityVisibleCharacterRange], 0, 10) && [e isAccessibilitySelectorAllowed:@selector(accessibilityLineForIndex:)]);
    // Another window's scale: places are in the window's points.
    ui_mac_a11y_set_ui_scale(ax, 2.0f);
    CHECK([e accessibilityFrameForRange:NSMakeRange(7, 2)].origin.x == 30 && at([e accessibilityRangeForPosition:NSMakePoint(32, 80)], 7, 1));
    ui_mac_a11y_set_ui_scale(ax, 1.0f);
    // A piece; then one that does not fit is refused, and nothing has changed.
    CHECK(put(ax, 2, 10, 5, "lynx", 14, 14) && eq([e accessibilityValue], "**one two\nlynx") && !put(ax, 2, 99, 0, "x", 0, 0) && eq([e accessibilityValue], "**one two\nlynx"));
    CHECK(put(ax, 2, 10, 4, "zebra", 14, 14));
    // A secure field takes no text, a node that is not there neither, and a piece needs a text, also at place 0.
    CHECK(!put(ax, 3, 0, UINT32_MAX, "zebra zebra", 0, 5) && !put(ax, 9, 0, UINT32_MAX, "zebra zebra", 0, 5) && !put(ax, 4, 0, 0, "zebra", 0, 0));
    CHECK(![secure accessibilityValue] && [secure accessibilityNumberOfCharacters] == 0 && [secure accessibilitySelectedTextRange].location == NSNotFound && ![secure accessibilitySelectedText]);
    CHECK([secure accessibilityRangeForLine:0].location == NSNotFound && ![secure accessibilityStringForRange:NSMakeRange(0, 5)] && [secure accessibilityVisibleCharacterRange].length == 0);
    CHECK([secure accessibilityRangeForPosition:NSMakePoint(16, 40)].location == NSNotFound && ![secure isAccessibilitySelectorAllowed:@selector(accessibilityRangeForLine:)] && eq([secure accessibilityRole], "AXTextField"));
    CHECK(eq([plain accessibilityValue], "abc") && eq([plain accessibilityRole], "AXTextField") && ![plain isAccessibilitySelectorAllowed:@selector(accessibilityStringForRange:)]);
    // The node's 8 bytes alone take its text; so does forgetting, and the node's turning into a secure field.
    CHECK(ui_mac_a11y_text_area(ax, m, 8) && eq([e accessibilityRole], "AXTextArea") && put(ax, 2, 0, UINT32_MAX, "**one two\nzebra", 6, 9));
    n = 0; u(2); u(0);
    CHECK(ui_mac_a11y_text_area(ax, m, 8) && eq([e accessibilityRole], "AXTextField") && !put(ax, 2, 0, 0, "x", 0, 0));
    CHECK(put(ax, 2, 0, UINT32_MAX, "**one two\nzebra", 6, 9));
    ui_mac_a11y_forget_texts(ax);
    CHECK(eq([e accessibilityRole], "AXTextField") && !put(ax, 2, 15, 0, "x", 0, 0) && put(ax, 2, 0, UINT32_MAX, "**one two\nzebra", 6, 9));
    UiA11yNode turned = nodes[1];
    turned.role = UI_A11Y_ROLE_SECURE_FIELD;
    CHECK(ui_mac_a11y_update(ax, &turned, 1, NULL, 0, (const uint8_t *)"Note", 4, 0, false) && ui_mac_a11y_update(ax, &nodes[1], 1, NULL, 0, (const uint8_t *)"Note", 4, 0, false));
    CHECK(!put(ax, 2, 15, 0, "x", 0, 0) && put(ax, 2, 0, UINT32_MAX, "**one two\nzebra", 6, 9));
    // Longer than its block, and gone while a reader holds the element: what is left behind is wiped.
    static char longer[1200];
    for (int i = 0; i < 1100; i += 11) memcpy(longer + i, "zebra word ", 11);
    watching = 1;
    CHECK(put(ax, 2, 15, 0, longer, 0, 0) && [e accessibilityNumberOfCharacters] == 1115);
    [e retain];
    uint64_t gone[] = { 2 };
    CHECK(ui_mac_a11y_update(ax, NULL, 0, gone, 1, (const uint8_t *)"", 0, 0, false) && ![e accessibilityStringForRange:NSMakeRange(0, 5)]);
    CHECK(!eq([e accessibilityValue], "zebra") && [e accessibilityNumberOfCharacters] == 0);
    // A node that comes again has nothing of the one before: a piece is refused, so that the whole is sent.
    CHECK(ui_mac_a11y_update(ax, nodes, 4, NULL, 0, (const uint8_t *)"Noteabc", 7, 2, true) && !put(ax, 2, 15, 0, "x", 0, 0) && put(ax, 2, 0, UINT32_MAX, "zebra crossing", 0, 0));
    ui_mac_a11y_destroy(ax);
    watching = 0;
    CHECK(freed_dirty == 0);
    printf("%s ax_area: %d checks, %d wrong, %d blocks left with words in them\n", bad ? "FAIL" : "PASS", checks, bad, freed_dirty);
    return bad != 0;
}
