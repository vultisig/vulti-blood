// A stand-in for the little of Foundation and AppKit that pkg/ui/mac/a11y_mac.m uses, so that its
// own logic can run on Linux over GCC's Objective-C runtime. Not Apple's: written from the names
// the file calls. Nothing is ever freed. It proves what a11y_mac.m answers, not what macOS asks.
#pragma once
#include <objc/runtime.h>
#include <objc/message.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>

typedef long NSInteger;
typedef unsigned long NSUInteger;
typedef double CGFloat;
typedef unsigned short unichar;
typedef struct { CGFloat x, y; } NSPoint;
typedef struct { CGFloat width, height; } NSSize;
typedef struct { NSPoint origin; NSSize size; } NSRect;
typedef struct { NSUInteger location, length; } NSRange;
#define NSNotFound 0x7fffffffffffffffL
#define nullable
#define NSZeroRect ((NSRect){0})
#define MIN(a, b) ((a) < (b) ? (a) : (b))
static inline NSRange NSMakeRange(NSUInteger a, NSUInteger b) { return (NSRange){a, b}; }
static inline NSPoint NSMakePoint(CGFloat x, CGFloat y) { return (NSPoint){x, y}; }
static inline NSRect NSMakeRect(CGFloat x, CGFloat y, CGFloat w, CGFloat h) { return (NSRect){{x, y}, {w, h}}; }
static inline BOOL NSIsEmptyRect(NSRect r) { return !(r.size.width > 0 && r.size.height > 0); }
static inline BOOL NSPointInRect(NSPoint p, NSRect r) {
    return p.x >= r.origin.x && p.y >= r.origin.y && p.x < r.origin.x + r.size.width && p.y < r.origin.y + r.size.height;
}
NSRect NSIntersectionRect(NSRect a, NSRect b);

typedef struct { unsigned long state; id __unsafe_unretained *itemsPtr; unsigned long *mutationsPtr; unsigned long extra[5]; } NSFastEnumerationState;

__attribute__((objc_root_class)) @interface NSObject { Class isa; }
+ (id)alloc;
+ (Class)class;
- (id)init;
- (id)retain;
- (void)release;
- (id)autorelease;
- (id)copy;
- (id)mutableCopy;
- (NSUInteger)hash;
- (BOOL)isEqual:(id)other;
- (BOOL)respondsToSelector:(SEL)s;
- (BOOL)isKindOfClass:(Class)c;
@end
@interface NSAutoreleasePool : NSObject
- (void)drain;
@end

@interface NSString : NSObject
+ (id)stringWithFormat:(NSString *)f, ...;
+ (id)stringWithUTF8String:(const char *)s;
- (id)initWithBytes:(const void *)b length:(NSUInteger)n encoding:(NSUInteger)e;
- (const char *)UTF8String;
- (NSUInteger)length;
- (BOOL)isEqualToString:(NSString *)s;
- (NSString *)substringWithRange:(NSRange)r;
@end
@interface NSConstantString : NSString { const char *c_string; unsigned int len; }
@end
@interface NSMutableString : NSString
+ (id)stringWithCapacity:(NSUInteger)n;
- (void)appendFormat:(NSString *)f, ...;
@end
#define NSUTF8StringEncoding 4ul

@interface NSNumber : NSObject
+ (id)numberWithUnsignedLongLong:(unsigned long long)v;
+ (id)numberWithUnsignedInteger:(NSUInteger)v;
+ (id)numberWithUnsignedInt:(unsigned)v;
+ (id)numberWithUnsignedLong:(unsigned long)v;
+ (id)numberWithLong:(long)v;
+ (id)numberWithInt:(int)v;
+ (id)numberWithInteger:(NSInteger)v;
+ (id)numberWithBool:(BOOL)v;
+ (id)numberWithFloat:(float)v;
+ (id)numberWithDouble:(double)v;
- (double)doubleValue;
- (NSUInteger)unsignedIntegerValue;
@end

@interface NSArray<T> : NSObject
+ (id)array;
+ (id)arrayWithObjects:(const id *)o count:(NSUInteger)n;
- (NSUInteger)count;
- (T)objectAtIndexedSubscript:(NSUInteger)i;
- (T)firstObject;
- (T)lastObject;
- (BOOL)containsObject:(id)o;
- (NSArray *)arrayByAddingObject:(id)o;
- (NSUInteger)countByEnumeratingWithState:(NSFastEnumerationState *)s objects:(id *)b count:(NSUInteger)n;
@property (readonly) NSUInteger count;
@property (readonly) T firstObject;
@property (readonly) T lastObject;
@end
@class NSIndexSet;
@interface NSMutableArray<T> : NSArray<T>
+ (id)arrayWithCapacity:(NSUInteger)n;
- (void)addObject:(T)o;
- (void)addObjectsFromArray:(NSArray *)a;
- (void)setObject:(T)o atIndexedSubscript:(NSUInteger)i;
- (void)removeAllObjects;
- (void)removeLastObject;
- (void)removeObjectsAtIndexes:(NSIndexSet *)s;
@end
@interface NSIndexSet : NSObject
@property (readonly) NSUInteger firstIndex;
- (NSUInteger)firstIndex;
@end
@interface NSMutableIndexSet : NSIndexSet
+ (id)indexSet;
- (void)addIndex:(NSUInteger)i;
@end
@interface NSDictionary<K, V> : NSObject
+ (id)dictionaryWithObjects:(const id *)o forKeys:(const id *)k count:(NSUInteger)n;
- (V)objectForKeyedSubscript:(K)k;
- (NSArray<V> *)allValues;
- (NSUInteger)count;
@property (readonly) NSUInteger count;
@property (readonly) NSArray<V> *allValues;
@end
@interface NSMutableDictionary<K, V> : NSDictionary<K, V>
+ (id)dictionary;
- (void)setObject:(V)o forKeyedSubscript:(K)k;
- (void)removeObjectForKey:(K)k;
- (void)removeAllObjects;
@end
@interface NSMutableSet<T> : NSObject
+ (id)set;
- (void)addObject:(T)o;
- (void)removeObject:(T)o;
- (void)removeAllObjects;
- (NSUInteger)count;
- (NSUInteger)countByEnumeratingWithState:(NSFastEnumerationState *)s objects:(id *)b count:(NSUInteger)n;
@property (readonly) NSUInteger count;
@end

#define CFBridgingRetain(x) ((void *)(x))
#define CFBridgingRelease(x) ((id)(x))
#define CFAutorelease(x) (x)

typedef NSString *NSAccessibilityRole;
typedef NSString *NSAccessibilitySubrole;
typedef NSString *NSAccessibilityActionName;
typedef NSString *NSAttributedStringKey;
typedef NSInteger NSAccessibilityPriorityLevel;
#define NSAccessibilityPressAction @"AXPress"
#define NSAccessibilityIncrementAction @"AXIncrement"
#define NSAccessibilityDecrementAction @"AXDecrement"
#define NSAccessibilityShowMenuAction @"AXShowMenu"
#define NSAccessibilityPriorityMedium 50
#define NSAccessibilityPriorityHigh 90
#define NSAccessibilityAnnouncementKey @"AXAnnouncementKey"
#define NSAccessibilityPriorityKey @"AXPriorityKey"
#define NSAccessibilityAnnouncementRequestedNotification @"AXAnnouncementRequested"
#define NSAccessibilityLayoutChangedNotification @"AXLayoutChanged"
#define NSAccessibilityTitleChangedNotification @"AXTitleChanged"
#define NSAccessibilitySelectedTextChangedNotification @"AXSelectedTextChanged"
#define NSAccessibilityValueChangedNotification @"AXValueChanged"
#define NSAccessibilityFocusedUIElementChangedNotification @"AXFocusedUIElementChanged"
NSString *NSAccessibilityRoleDescription(NSString *role, NSString *subrole);
NSString *NSAccessibilityActionDescription(NSString *action);
NSArray *NSAccessibilityUnignoredChildren(NSArray *a);
extern id g_view_parent;
void NSAccessibilityPostNotification(id element, NSString *name);
void NSAccessibilityPostNotificationWithUserInfo(id element, NSString *name, NSDictionary *info);
extern unsigned g_posted;  // notifications so far
extern id g_focus_told;  // the last one that was told to have the focus

@class NSCursor;
@interface NSWindow : NSObject
- (NSRect)convertRectToScreen:(NSRect)r;
- (void)invalidateCursorRectsForView:(id)v;
// A sheet over it: none here (since the alerts of the system).
- (NSWindow *)attachedSheet;
@property (readonly) NSWindow *attachedSheet;
@end
@interface NSView : NSObject { NSWindow *_window; }
@property (nonatomic, retain) NSWindow *window;
- (void)setAccessibilityParent:(id)p;
@property (readonly) NSRect visibleRect;
- (NSRect)visibleRect;
- (NSRect)convertRect:(NSRect)r toView:(NSView *)v;
- (void)addCursorRect:(NSRect)r cursor:(NSCursor *)c;
@end
@interface NSCursor : NSObject
@property (class, readonly) NSCursor *IBeamCursor;
+ (NSCursor *)IBeamCursor;
@end
@protocol NSTextInputClient
- (NSRange)selectedRange;
@end
@interface NSAccessibilityElement : NSObject
@property (readonly) NSArray *accessibilityChildren;
- (NSArray *)accessibilityChildren;
- (BOOL)isAccessibilitySelectorAllowed:(SEL)s;
@end
// AppKit declares these for every object, but NSAccessibilityElement does not have them (measured on
// macOS 26.6): a call to super must end the program here too.
@interface NSObject (NSAccessibility)
- (NSArray *)accessibilityActionNames;
- (void)accessibilityPerformAction:(NSString *)a;
@end
