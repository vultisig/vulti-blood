// What a11y_mac.m does with a shown secret that may be read out, on Linux, over the stand-in for
// AppKit of mac/ui-probes/a11y. Built by `linux.sh ax`; `free` is wrapped, to see what goes back.
#import <Cocoa/Cocoa.h>
#include <stdlib.h>
#include <string.h>
#include "ui_abi.h"

@interface NSAccessibilityElement (Asked)
- (NSString *)accessibilityRole;
- (NSString *)accessibilityLabel;
- (id)accessibilityValue;
@end

static int bad, checks, freed_dirty;
#define CHECK(x) do { checks++; if (!(x)) { printf("ax_secret.m:%d: %s\n", __LINE__, #x); bad++; } } while (0)
static void act(void *c, uint32_t a, uint64_t id) { (void)c; (void)a; (void)id; }
static BOOL eq(NSString *a, const char *b) { return a && strcmp([a UTF8String], b) == 0; }

static void *watched; // The block that holds the secret, and how much of it.
void __real_free(void *p);
void __wrap_free(void *p);
void __wrap_free(void *p) {
    if (p && p == watched) {
        for (int i = 0; i < 6; i++) freed_dirty += ((unsigned char *)p)[i] != 0;
        watched = NULL;
    }
    __real_free(p);
}
@interface NSAccessibilityElement (Bytes)
- (uint8_t *)secretBytes;
@end

static bool put(UiMacA11y *ax, const char *text, uint32_t len, const uint64_t *gone, uint64_t g) {
    UiA11yNode n[] = {
        {.id = 1, .role = UI_A11Y_ROLE_GROUP, .w = 100, .h = 100},
        {.id = 2, .parent = 1, .role = UI_A11Y_ROLE_LABEL, .flags = UI_A11Y_FLAG_SECURE, .w = 100, .h = 20,
            .label_at = 0, .label_len = 4, .value_at = 4, .value_len = len},
    };
    return ui_mac_a11y_update(ax, n, g ? 1 : 2, gone, g, (const uint8_t *)text, strlen(text), 0, false);
}

int main(void) {
    UiMacA11y *ax = ui_mac_a11y_create(NULL, act, NULL);
    CHECK(put(ax, "Codehunter", 6, NULL, 0));
    NSArray *roots = ui_mac_a11y_shown_roots(ax);
    NSAccessibilityElement *e = roots[0];
    CHECK(eq([e accessibilityLabel], "Code") && eq([e accessibilityValue], "hunter"));
    watched = [e secretBytes];
    CHECK(watched != NULL && put(ax, "Codehuntex", 6, NULL, 0) && watched == NULL && freed_dirty == 0);
    CHECK(eq([e accessibilityValue], "huntex"));
    // Not to be read out any more: the label alone, as its value, and no bytes kept.
    watched = [e secretBytes];
    CHECK(put(ax, "Code", 0, NULL, 0) && watched == NULL && freed_dirty == 0 && [e secretBytes] == NULL);
    CHECK(eq([e accessibilityValue], "Code") && ![e accessibilityLabel]);
    // Gone from the tree while a reader still holds the object.
    CHECK(put(ax, "Codehunter", 6, NULL, 0));
    [e retain];
    watched = [e secretBytes];
    uint64_t gone = 2;
    CHECK(watched != NULL && put(ax, "Code", 0, &gone, 1) && watched == NULL && freed_dirty == 0 && [e secretBytes] == NULL);
    ui_mac_a11y_destroy(ax);
    printf("%d checks, %d wrong\n", checks, bad);
    return bad != 0;
}
