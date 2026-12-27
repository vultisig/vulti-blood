// Runs sys_stack of pkg/ui/mac/system_mac.inc, cut out by stack-stub.sh, on Linux: GNU's Objective-C
// runtime and the few classes it needs, written here. The real NSView is only on a Mac.
#include <stdint.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
typedef signed char BOOL_;
#define BOOL BOOL_
#define YES ((BOOL)1)
#define NO ((BOOL)0)
typedef unsigned long NSUInteger;
extern id class_createInstance(Class, size_t);
extern Class class_getSuperclass(Class);
typedef struct { unsigned long state; id __unsafe_unretained *itemsPtr; unsigned long *mutationsPtr; unsigned long extra[5]; } NSFastEnumerationState;
__attribute__((objc_root_class)) @interface NSObject { Class isa; }
@end
@implementation NSObject
+ (id)alloc { return class_createInstance((Class)self, 0); }
+ (Class)class { return (Class)self; }
- (id)init { return self; }
- (id)retain { return self; }
- (id)autorelease { return self; }
- (void)release {}
- (BOOL)isKindOfClass:(Class)c { for (Class k = isa; k; k = class_getSuperclass(k)) if (k == c) return YES; return NO; }
@end
@interface NSArray<T> : NSObject { @public id v[16]; unsigned long n, changed; }
- (NSUInteger)count;
- (unsigned long)countByEnumeratingWithState:(NSFastEnumerationState *)st objects:(id *)b count:(unsigned long)c;
@end
@implementation NSArray
- (NSUInteger)count { return n; }
- (unsigned long)countByEnumeratingWithState:(NSFastEnumerationState *)st objects:(id *)b count:(unsigned long)c {
    (void)b; (void)c;
    if (st->state) return 0;
    st->state = 1; st->itemsPtr = v; st->mutationsPtr = &changed; return n; }
@end
@interface NSMutableArray<T> : NSArray<T>
+ (id)arrayWithCapacity:(NSUInteger)c;
- (void)addObject:(T)o;
@end
@implementation NSMutableArray
+ (id)arrayWithCapacity:(NSUInteger)c { (void)c; return [[self alloc] init]; }
- (void)addObject:(id)o { v[n++] = o; changed++; }
@end
static int g_sets;
@interface NSView : NSObject { NSArray *subs; }
- (NSArray<NSView *> *)subviews;
- (void)setSubviews:(NSArray *)a;
@end
@implementation NSView
- (NSArray *)subviews { return subs; }
- (void)setSubviews:(NSArray *)a { g_sets++; subs = a; }
@end
@interface CATransaction : NSObject
+ (void)begin; + (void)commit; + (void)setDisableActions:(BOOL)b;
@end
@implementation CATransaction
+ (void)begin {} + (void)commit {} + (void)setDisableActions:(BOOL)b { (void)b; }
@end
@interface UiSurfaceBox : NSView { BOOL over; }
- (BOOL)over; - (void)setOver:(BOOL)b;
@end
@implementation UiSurfaceBox
- (BOOL)over { return over; } - (void)setOver:(BOOL)b { over = b; }
@end
@interface UiCaretBox : NSView
@end
@implementation UiCaretBox
@end
typedef struct { NSView *overlay_metal_view; } MacShell;
#include "stack_cut.inc"

static NSView *g_v[7]; // backdrop, metal view, the app's own, two boxes in the page, two in overlays, by letter
static bool stacks(MacShell *s, NSView *root, const char *from, const char *to, int sets) {
    const char *names = "bmapqXY";
    NSMutableArray *a = [NSMutableArray arrayWithCapacity:8];
    for (const char *c = from; *c; c++) [a addObject:*c == 'O' ? s->overlay_metal_view : g_v[strchr(names, *c) - names]];
    root.subviews = a; g_sets = 0;
    sys_stack(s, root);
    char got[17] = { 0 }; int k = 0;
    for (NSView *v in root.subviews) {
        char c = 'O';
        for (int i = 0; i < 7; i++) if (g_v[i] == v) c = names[i];
        got[k++] = c; }
    bool ok = strcmp(got, to) == 0 && g_sets == sets;
    printf("%s %-8s -> %-8s (wanted %s, %d reorders)\n", ok ? "ok    " : "FAILED", from, got, to, g_sets);
    return ok;
}
int main(void) {
    for (int i = 0; i < 7; i++) g_v[i] = i < 3 ? [[NSView alloc] init] : [[UiSurfaceBox alloc] init];
    [(UiSurfaceBox *)g_v[5] setOver:YES]; [(UiSurfaceBox *)g_v[6] setOver:YES];
    NSView *root = [[NSView alloc] init];
    MacShell with = { [[NSView alloc] init] }, without = { 0 };
    bool ok = stacks(&with, root, "bmpO", "bmpO", 0);
    ok &= stacks(&with, root, "bmpOX", "bmpOX", 0);      // stands: nothing is touched
    ok &= stacks(&with, root, "bmXpO", "bmpOX", 1);      // the overlay came last
    ok &= stacks(&with, root, "bmXYqpOa", "bmqpaOXY", 1); // a view of the app's own came later; the rest keep their order
    ok &= stacks(&without, root, "bmXp", "bmpX", 1);     // no overlay layer
    [(UiSurfaceBox *)g_v[5] setOver:NO];
    ok &= stacks(&with, root, "bmpOX", "bmpXO", 1);      // the sheet is gone, the slot is in the page now
    puts(ok ? "sys_stack: ok" : "sys_stack: FAILED"); return !ok;
}
