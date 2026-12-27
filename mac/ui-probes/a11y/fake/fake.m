// See Cocoa/Cocoa.h. Storage is C++-free and leaks on purpose.
#include "Cocoa/Cocoa.h"
#include <stdarg.h>
#include <stdlib.h>
#include <string.h>

unsigned g_posted;
id g_focus_told;
NSRect NSIntersectionRect(NSRect a, NSRect b) {
    double x0 = a.origin.x > b.origin.x ? a.origin.x : b.origin.x, y0 = a.origin.y > b.origin.y ? a.origin.y : b.origin.y;
    double x1 = MIN(a.origin.x + a.size.width, b.origin.x + b.size.width), y1 = MIN(a.origin.y + a.size.height, b.origin.y + b.size.height);
    return x1 > x0 && y1 > y0 ? NSMakeRect(x0, y0, x1 - x0, y1 - y0) : NSZeroRect;
}
void objc_enumerationMutation(id o) { (void)o; fputs("mutated while enumerated\n", stderr); abort(); }
NSString *NSAccessibilityRoleDescription(NSString *role, NSString *sub) { return sub ?: role; }
NSString *NSAccessibilityActionDescription(NSString *a) { return a; }
NSArray *NSAccessibilityUnignoredChildren(NSArray *a) { return a; }
id g_view_parent;
void NSAccessibilityPostNotification(id e, NSString *n) { if ([n isEqualToString:NSAccessibilityFocusedUIElementChangedNotification]) g_focus_told = e; g_posted++; }
void NSAccessibilityPostNotificationWithUserInfo(id e, NSString *n, NSDictionary *i) { (void)e; (void)n; (void)i; g_posted++; }

@implementation NSObject
+ (id)alloc { return class_createInstance(self, 0); }
+ (Class)class { return self; }
- (id)init { return self; }
- (id)retain { return self; }
- (void)release {}
- (id)autorelease { return self; }
- (id)copy { return self; }
- (NSUInteger)hash { return (NSUInteger)self; }
- (BOOL)isEqual:(id)o { return self == o; }
- (BOOL)respondsToSelector:(SEL)s { return class_respondsToSelector(object_getClass(self), s); }
- (BOOL)isKindOfClass:(Class)c { for (Class k = object_getClass(self); k; k = class_getSuperclass(k)) if (k == c) return YES; return NO; }
@end
@implementation NSAutoreleasePool
- (void)drain {}
@end

@interface FStr : NSMutableString { @public char *_s; }
@end
static FStr *str_of(const char *s, size_t n) {
    FStr *o = [FStr alloc];
    o->_s = malloc(n + 1); memcpy(o->_s, s, n); o->_s[n] = 0;
    return o;
}
@implementation NSString
+ (id)alloc { return self == [NSString class] ? [FStr alloc] : class_createInstance(self, 0); }
+ (id)stringWithUTF8String:(const char *)s { return str_of(s, strlen(s)); }
+ (id)stringWithFormat:(NSString *)f, ... {
    char b[512]; va_list v; va_start(v, f); vsnprintf(b, sizeof b, [f UTF8String], v); va_end(v);
    return str_of(b, strlen(b));
}
- (id)initWithBytes:(const void *)b length:(NSUInteger)n encoding:(NSUInteger)e { (void)e; return str_of(b, n); }
- (const char *)UTF8String { return ""; }
- (NSUInteger)length {
    NSUInteger n = 0;  // UTF-16 units
    for (const unsigned char *p = (const unsigned char *)[self UTF8String]; *p; p++) n += (*p & 0xC0) != 0x80 ? (*p >= 0xF0 ? 2 : 1) : 0;
    return n;
}
- (BOOL)isEqualToString:(NSString *)s { return s && strcmp([self UTF8String], [s UTF8String]) == 0; }
- (BOOL)isEqual:(id)o { return [self isEqualToString:o]; }
- (NSString *)substringWithRange:(NSRange)r { return str_of([self UTF8String] + r.location, r.length); }  // ASCII only
@end
@implementation NSConstantString
- (const char *)UTF8String { return c_string; }
@end
@implementation NSMutableString
+ (id)stringWithCapacity:(NSUInteger)n { (void)n; return str_of("", 0); }
- (void)appendFormat:(NSString *)f, ... { (void)f; abort(); }
@end
@implementation FStr
- (const char *)UTF8String { return _s; }
@end

@interface FNum : NSNumber { @public double _d; unsigned long long _u; BOOL _whole; }
@end
@implementation NSNumber
static id whole(unsigned long long v) { FNum *n = [FNum alloc]; n->_u = v; n->_d = (double)(long long)v; n->_whole = YES; return n; }
static id real(double v) { if (v == (double)(long long)v) return whole((unsigned long long)(long long)v); FNum *n = [FNum alloc]; n->_d = v; return n; }
+ (id)numberWithUnsignedLongLong:(unsigned long long)v { return whole(v); }
+ (id)numberWithUnsignedInteger:(NSUInteger)v { return whole(v); }
+ (id)numberWithUnsignedInt:(unsigned)v { return whole(v); }
+ (id)numberWithUnsignedLong:(unsigned long)v { return whole(v); }
+ (id)numberWithLong:(long)v { return whole((unsigned long long)v); }
+ (id)numberWithInt:(int)v { return whole((unsigned long long)(long long)v); }
+ (id)numberWithInteger:(NSInteger)v { return whole((unsigned long long)v); }
+ (id)numberWithBool:(BOOL)v { return whole(v); }
+ (id)numberWithFloat:(float)v { return real(v); }
+ (id)numberWithDouble:(double)v { return real(v); }
- (double)doubleValue { return ((FNum *)self)->_d; }
- (NSUInteger)unsignedIntegerValue { return ((FNum *)self)->_u; }
@end
@implementation FNum
- (NSUInteger)hash { return _whole ? _u : (NSUInteger)(_d * 1000); }
- (BOOL)isEqual:(id)o { FNum *n = o; return n && n->_whole == _whole && (_whole ? n->_u == _u : n->_d == _d); }
@end

@interface FArr : NSMutableArray { @public id *_o; NSUInteger _n, _cap; unsigned long _mut; }
@end
static FArr *arr(void) { return [FArr alloc]; }
static NSUInteger walk(FArr *a, NSFastEnumerationState *s) {
    if (s->state >= a->_n) return 0;
    s->itemsPtr = a->_o; s->mutationsPtr = &a->_mut; s->state = a->_n;
    return a->_n;
}
@implementation NSArray
@dynamic count, firstObject, lastObject;
+ (id)array { return arr(); }
+ (id)arrayWithObjects:(const id *)o count:(NSUInteger)n { FArr *a = arr(); for (NSUInteger i = 0; i < n; i++) [a addObject:o[i]]; return a; }
- (NSUInteger)count { return ((FArr *)self)->_n; }
- (id)objectAtIndexedSubscript:(NSUInteger)i { FArr *a = (FArr *)self; if (i >= a->_n) { fputs("index out of range\n", stderr); abort(); } return a->_o[i]; }
- (id)firstObject { FArr *a = (FArr *)self; return a->_n ? a->_o[0] : nil; }
- (id)lastObject { FArr *a = (FArr *)self; return a->_n ? a->_o[a->_n - 1] : nil; }
- (BOOL)containsObject:(id)o { FArr *a = (FArr *)self; for (NSUInteger i = 0; i < a->_n; i++) if ([a->_o[i] isEqual:o]) return YES; return NO; }
- (NSArray *)arrayByAddingObject:(id)o { FArr *a = arr(); [a addObjectsFromArray:self]; [a addObject:o]; return a; }
- (NSUInteger)countByEnumeratingWithState:(NSFastEnumerationState *)s objects:(id *)b count:(NSUInteger)n { (void)b; (void)n; return walk((FArr *)self, s); }
- (id)copy { FArr *a = arr(); [a addObjectsFromArray:self]; return a; }
- (id)mutableCopy { return [self copy]; }
@end
@implementation NSMutableArray
+ (id)arrayWithCapacity:(NSUInteger)n { (void)n; return arr(); }
- (void)addObject:(id)o {
    FArr *a = (FArr *)self; if (!o) { fputs("nil in an array\n", stderr); abort(); }
    if (a->_n == a->_cap) { a->_cap = a->_cap ? a->_cap * 2 : 8; a->_o = realloc(a->_o, a->_cap * sizeof(id)); }
    a->_o[a->_n++] = o; a->_mut++;
}
- (void)addObjectsFromArray:(NSArray *)b { FArr *s = (FArr *)b; for (NSUInteger i = 0; s && i < s->_n; i++) [self addObject:s->_o[i]]; }
- (void)setObject:(id)o atIndexedSubscript:(NSUInteger)i { FArr *a = (FArr *)self; if (i >= a->_n || !o) abort(); a->_o[i] = o; }
- (void)removeAllObjects { FArr *a = (FArr *)self; a->_n = 0; a->_mut++; }
- (void)removeLastObject { FArr *a = (FArr *)self; if (a->_n) a->_n--; a->_mut++; }
@end
@interface FIdx : NSMutableIndexSet { @public NSUInteger *_i; NSUInteger _n; }
@end
@implementation NSMutableArray (Idx)
- (void)removeObjectsAtIndexes:(NSIndexSet *)s {
    FArr *a = (FArr *)self; FIdx *x = (FIdx *)s; NSUInteger w = 0;
    for (NSUInteger i = 0; i < a->_n; i++) { BOOL hit = NO; for (NSUInteger k = 0; k < x->_n; k++) if (x->_i[k] == i) hit = YES; if (!hit) a->_o[w++] = a->_o[i]; }
    a->_n = w; a->_mut++;
}
@end
@implementation FArr
@end
@implementation NSIndexSet
@dynamic firstIndex;
- (NSUInteger)firstIndex { FIdx *x = (FIdx *)self; NSUInteger m = (NSUInteger)NSNotFound; for (NSUInteger k = 0; k < x->_n; k++) if (x->_i[k] < m) m = x->_i[k]; return m; }
@end
@implementation NSMutableIndexSet
+ (id)indexSet { return [FIdx alloc]; }
- (void)addIndex:(NSUInteger)i { FIdx *x = (FIdx *)self; x->_i = realloc(x->_i, (x->_n + 1) * sizeof i); x->_i[x->_n++] = i; }
@end
@implementation FIdx
@end

typedef struct FEnt { id k, v; struct FEnt *next; } FEnt;
@interface FDic : NSMutableDictionary { @public FEnt *_b[4096]; NSUInteger _n; }
@end
static FEnt **slot(FDic *d, id k) { FEnt **e = &d->_b[[k hash] * 2654435761u % 4096]; while (*e && ![(*e)->k isEqual:k]) e = &(*e)->next; return e; }
@implementation NSDictionary
@dynamic count, allValues;
+ (id)dictionaryWithObjects:(const id *)o forKeys:(const id *)k count:(NSUInteger)n { FDic *d = [FDic alloc]; for (NSUInteger i = 0; i < n; i++) d[k[i]] = o[i]; return d; }
- (id)objectForKeyedSubscript:(id)k { FEnt *e = *slot((FDic *)self, k); return e ? e->v : nil; }
- (NSArray *)allValues { FArr *a = arr(); FDic *d = (FDic *)self; for (int i = 0; i < 4096; i++) for (FEnt *e = d->_b[i]; e; e = e->next) [a addObject:e->v]; return a; }
- (NSUInteger)count { return ((FDic *)self)->_n; }
@end
@implementation NSMutableDictionary
+ (id)dictionary { return [FDic alloc]; }
- (void)setObject:(id)o forKeyedSubscript:(id)k {
    FDic *d = (FDic *)self; FEnt **e = slot(d, k); if (!o) abort();
    if (!*e) { *e = calloc(1, sizeof(FEnt)); (*e)->k = k; d->_n++; }
    (*e)->v = o;
}
- (void)removeObjectForKey:(id)k { FDic *d = (FDic *)self; FEnt **e = slot(d, k); if (*e) { *e = (*e)->next; d->_n--; } }
- (void)removeAllObjects { FDic *d = (FDic *)self; memset(d->_b, 0, sizeof d->_b); d->_n = 0; }
@end
@implementation FDic
@end
@interface FSet : NSMutableSet { @public FArr *_a; }
@end
@implementation NSMutableSet
@dynamic count;
+ (id)set { FSet *s = [FSet alloc]; s->_a = arr(); return s; }
- (void)addObject:(id)o { FArr *a = ((FSet *)self)->_a; if (![a containsObject:o]) [a addObject:o]; }
- (void)removeObject:(id)o { FArr *a = ((FSet *)self)->_a; NSUInteger w = 0; for (NSUInteger i = 0; i < a->_n; i++) if (a->_o[i] != o) a->_o[w++] = a->_o[i]; a->_n = w; a->_mut++; }
- (void)removeAllObjects { [((FSet *)self)->_a removeAllObjects]; }
- (NSUInteger)count { return [((FSet *)self)->_a count]; }
- (NSUInteger)countByEnumeratingWithState:(NSFastEnumerationState *)s objects:(id *)b count:(NSUInteger)n { (void)b; (void)n; return walk(((FSet *)self)->_a, s); }
@end
@implementation FSet
@end

@implementation NSWindow
- (NSRect)convertRectToScreen:(NSRect)r { return r; }
- (void)invalidateCursorRectsForView:(id)v { (void)v; }
- (NSWindow *)attachedSheet { return nil; }
@end
@implementation NSView
@dynamic visibleRect;
- (NSWindow *)window { return _window; }
- (void)setWindow:(NSWindow *)w { _window = w; }
- (void)setAccessibilityParent:(id)p { g_view_parent = p; }
- (NSRect)visibleRect { return NSMakeRect(0, 0, 1000, 1000); }
- (NSRect)convertRect:(NSRect)r toView:(NSView *)v { (void)v; return r; }
- (void)addCursorRect:(NSRect)r cursor:(NSCursor *)c { (void)r; (void)c; }
@end
@implementation NSCursor
+ (NSCursor *)IBeamCursor { return [self alloc]; }
@end
@implementation NSAccessibilityElement
@dynamic accessibilityChildren;
- (NSArray *)accessibilityChildren { return nil; }
- (BOOL)isAccessibilitySelectorAllowed:(SEL)s { (void)s; return YES; }
// AppKit keeps it; here nothing asks for it again.
- (void)setAccessibilitySelectedTextRange:(NSRange)r { (void)r; }
@end

// A method that nothing implements: say which, and end the program, as macOS does.
static void unrecognized(id o, SEL s) { printf("-[%s %s]: unrecognized selector, 1 wrong\n", object_getClassName(o), sel_getName(s)); exit(1); }
static IMP no_method(id o, SEL s) { (void)o; (void)s; return (IMP)unrecognized; }
__attribute__((constructor)) static void say_unrecognized(void) { __objc_msg_forward2 = no_method; }

// What clang's code for this runtime family calls and GCC's libobjc lacks.
static void nothing(void) {}
IMP objc_msg_lookup_stret(id o, SEL s) { return o ? objc_msg_lookup(o, s) : (IMP)nothing; }
void *objc_autoreleasePoolPush(void) { return NULL; }
void objc_autoreleasePoolPop(void *p) { (void)p; }
// Clang only takes a[b] for a runtime that lays out instance variables at load time, which GCC's
// does not. So that is done here, before a module reaches it: a class's size arrives as minus what
// it adds, and its offsets count from the end of its superclass.
struct ivar_list { int count; struct { const char *name, *type; int offset; } at[]; };
struct cls {
    struct cls *meta; const char *super; const char *name; long version; unsigned long info; long size;
    struct ivar_list *ivars; void *rest[6]; long abi; int **offsets;
};
struct symtab { unsigned long nsel; void *sel; unsigned short nclass, ncat; struct cls *defs[]; };
struct module { long version; unsigned long size; const char *name; struct symtab *tab; };
static struct { const char *name; long size; } known[256];
static int nknown;
static long size_of(struct symtab *t, const char *name);
static void lay_out(struct symtab *t, struct cls *c) {
    for (int i = 0; i < nknown; i++) if (!strcmp(known[i].name, c->name)) return;
    long base = c->super ? size_of(t, c->super) : 0;
    if (c->size < 0) c->size = base - c->size; else if (c->super) c->size = base;
    for (int i = 0; c->super && c->ivars && i < c->ivars->count; i++) {
        c->ivars->at[i].offset += (int)base;
        if (c->offsets && c->offsets[i]) *c->offsets[i] = c->ivars->at[i].offset;
    }
    known[nknown].name = c->name; known[nknown++].size = c->size;
}
static long size_of(struct symtab *t, const char *name) {
    for (int i = 0; i < nknown; i++) if (!strcmp(known[i].name, name)) return known[i].size;
    for (int i = 0; i < t->nclass; i++) if (!strcmp(t->defs[i]->name, name)) { lay_out(t, t->defs[i]); return t->defs[i]->size; }
    fprintf(stderr, "no class %s yet\n", name); abort();
}
void __real___objc_exec_class(struct module *m);
void __wrap___objc_exec_class(struct module *m) {
    m->version = 8;  // the number apart, the record is GCC's
    if (getenv("LAYOUT")) for (int i = 0; i < m->tab->nclass; i++) { struct cls *c = m->tab->defs[i]; fprintf(stderr, "%s : %s size %ld ivars %d abi %ld off %p\n", c->name, c->super, c->size, c->ivars ? c->ivars->count : 0, c->abi, (void *)c->offsets); for (int k = 0; c->ivars && k < c->ivars->count; k++) fprintf(stderr, "   %s %s %d -> %d\n", c->ivars->at[k].name, c->ivars->at[k].type, c->ivars->at[k].offset, c->offsets && c->offsets[k] ? *c->offsets[k] : -1); }
    for (int i = 0; i < m->tab->nclass; i++) lay_out(m->tab, m->tab->defs[i]);
    __real___objc_exec_class(m);
}
