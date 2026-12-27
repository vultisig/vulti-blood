// A hand-written excerpt of Apple's headers, from memory, so that system_mac.inc can be
// type-checked where there is no SDK. It proves syntax, ARC rules and our own types; it cannot
// prove that Apple's classes really look like this. The Mac steps compile against the real ones.
#pragma once
#include <pthread.h>
#include <math.h>
#ifndef M_PI // strict C leaves it out, Apple's headers do not
#define M_PI 3.14159265358979323846
#define M_PI_2 1.57079632679489661923
#endif
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#pragma clang assume_nonnull begin
typedef bool BOOL;
#define YES ((BOOL)1)
#define NO ((BOOL)0)
#define nil ((id)0)
typedef long NSInteger;
typedef unsigned long NSUInteger;
typedef double CGFloat;
typedef unsigned short unichar;
typedef struct { CGFloat x, y; } NSPoint;
typedef struct { CGFloat width, height; } NSSize;
typedef struct { NSPoint origin; NSSize size; } NSRect;
static const NSPoint NSZeroPoint = { 0, 0 };
static const NSRect NSZeroRect = { { 0, 0 }, { 0, 0 } };
static inline NSPoint NSMakePoint(CGFloat x, CGFloat y) { return (NSPoint){ x, y }; }
static inline NSRect NSMakeRect(CGFloat x, CGFloat y, CGFloat w, CGFloat h) { return (NSRect){ { x, y }, { w, h } }; }
static inline NSSize NSMakeSize(CGFloat w, CGFloat h) { return (NSSize){ w, h }; }
static inline CGFloat NSMaxY(NSRect r) { return r.origin.y + r.size.height; }
NSRect NSIntersectionRect(NSRect a, NSRect b);
BOOL NSEqualRects(NSRect a, NSRect b);
@class NSString, NSArray<T>, NSURL, NSError, NSNotification, NSEvent, NSWindow, NSMenu, NSView, NSImage, UTType, NSPasteboard;
__attribute__((objc_root_class)) @interface NSObject
+ (instancetype)alloc;
- (instancetype)init;
+ (Class)class;
- (BOOL)isKindOfClass:(Class)c;
- (id)copy;
- (void)addObserver:(NSObject *)o forKeyPath:(NSString *)k options:(NSUInteger)opt context:(nullable void *)ctx;
- (void)removeObserver:(NSObject *)o forKeyPath:(NSString *)k;
@end
@protocol NSObject
@end
@interface NSObject () <NSObject>
@end
@protocol NSCopying
@end
typedef double NSTimeInterval;
typedef NSUInteger NSStringEncoding;
enum { NSUTF8StringEncoding = 4 };
typedef enum : NSInteger { NSOrderedAscending = -1, NSOrderedSame, NSOrderedDescending } NSComparisonResult;
@interface NSString : NSObject <NSCopying>
@property(readonly) NSUInteger length;
@property(readonly, copy) NSString *lowercaseString;
- (unichar)characterAtIndex:(NSUInteger)i;
@property(nullable, readonly) const char *UTF8String;
- (nullable instancetype)initWithBytes:(const void *)b length:(NSUInteger)n encoding:(NSStringEncoding)e;
+ (instancetype)stringWithCharacters:(const unichar *)c length:(NSUInteger)n;
+ (nullable instancetype)stringWithUTF8String:(const char *)s;
- (BOOL)isEqualToString:(NSString *)s;
- (NSComparisonResult)caseInsensitiveCompare:(NSString *)s;
@end
@interface NSConstantString : NSString
@end
typedef struct { unsigned long state; id __unsafe_unretained _Nullable *_Nullable itemsPtr; unsigned long *_Nullable mutationsPtr; unsigned long extra[5]; } NSFastEnumerationState;
@protocol NSFastEnumeration
- (NSUInteger)countByEnumeratingWithState:(NSFastEnumerationState *)s objects:(id __unsafe_unretained _Nullable [_Nonnull])b count:(NSUInteger)n;
@end
@interface NSArray<__covariant T> : NSObject <NSFastEnumeration>
@property(readonly) NSUInteger count;
+ (instancetype)arrayWithObjects:(const T _Nonnull [_Nullable])o count:(NSUInteger)n;
- (BOOL)containsObject:(T)o;
- (NSArray<T> *)arrayByAddingObject:(T)o;
- (NSArray<T> *)arrayByAddingObjectsFromArray:(NSArray<T> *)a;
@end
@interface NSMutableArray<T> : NSArray<T>
+ (instancetype)array;
+ (instancetype)arrayWithCapacity:(NSUInteger)n;
- (void)addObject:(T)o;
@end
@interface NSDictionary<__covariant K, __covariant V> : NSObject <NSFastEnumeration>
@property(readonly, copy) NSArray<K> *allKeys;
+ (instancetype)dictionaryWithObjects:(const V _Nonnull [_Nullable])o forKeys:(const K<NSCopying> _Nonnull [_Nullable])k count:(NSUInteger)n;
- (nullable V)objectForKeyedSubscript:(K)k;
@end
@interface NSMutableDictionary<K, V> : NSDictionary<K, V>
+ (instancetype)dictionary;
- (void)setObject:(nullable V)o forKeyedSubscript:(K<NSCopying>)k;
- (void)removeObjectForKey:(K)k;
@end
@interface NSNumber : NSObject <NSCopying>
+ (NSNumber *)numberWithUnsignedInt:(unsigned)v;
+ (NSNumber *)numberWithBool:(BOOL)v;
+ (NSNumber *)numberWithDouble:(double)v;
@property(readonly) unsigned unsignedIntValue;
@end
@interface NSMutableSet<T> : NSObject <NSFastEnumeration>
+ (instancetype)set;
- (void)addObject:(T)o;
- (BOOL)containsObject:(T)o;
@end
@interface NSMutableIndexSet : NSObject
+ (instancetype)indexSet;
- (void)addIndex:(NSUInteger)i;
- (BOOL)containsIndex:(NSUInteger)i;
@end
@interface NSData : NSObject
@property(readonly) NSUInteger length;
+ (instancetype)dataWithBytes:(nullable const void *)b length:(NSUInteger)n;
- (void)getBytes:(void *)b length:(NSUInteger)n;
@property(readonly) const void *bytes;
- (instancetype)initWithBytesNoCopy:(void *)b length:(NSUInteger)n deallocator:(nullable void (^)(void *, NSUInteger))d;
- (BOOL)writeToURL:(NSURL *)u options:(NSUInteger)o error:(NSError *_Nullable *_Nullable)e;
@end
@interface NSURL : NSObject <NSCopying>
@property(readonly, getter=isFileURL) BOOL fileURL;
@property(readonly) const char *fileSystemRepresentation;
@property(nullable, readonly, copy) NSString *absoluteString;
@property(nullable, readonly, copy) NSURL *filePathURL;
@end
typedef NSString *NSErrorDomain;
extern NSErrorDomain const NSCocoaErrorDomain;
enum { NSFileWriteUnknownError = 512 };
@interface NSError : NSObject
+ (instancetype)errorWithDomain:(NSErrorDomain)d code:(NSInteger)c userInfo:(nullable NSDictionary *)u;
@end
@interface NSNotification : NSObject
@property(readonly) id object;
@end
@interface NSNotificationCenter : NSObject
- (void)addObserver:(id)o selector:(SEL)s name:(nullable NSString *)n object:(nullable id)obj;
@end
@interface NSUserDefaults : NSObject
@property(class, readonly, strong) NSUserDefaults *standardUserDefaults;
- (nullable NSString *)stringForKey:(NSString *)k;
@end
@interface NSProcessInfo : NSObject
@property(class, readonly, strong) NSProcessInfo *processInfo;
@property(readonly, copy) NSString *processName;
@property(readonly) double systemUptime;
@end
@interface NSThread : NSObject
@property(class, readonly) BOOL isMainThread;
@end
@interface NSOperationQueue : NSObject
@end
typedef void (^dispatch_block_t)(void);
typedef struct dispatch_queue_s *dispatch_queue_t;
typedef long dispatch_once_t;
dispatch_queue_t dispatch_get_main_queue(void);
void dispatch_async(dispatch_queue_t q, dispatch_block_t b);
typedef unsigned long long dispatch_time_t;
#define DISPATCH_TIME_NOW 0ull
#define NSEC_PER_SEC 1000000000ull
dispatch_time_t dispatch_time(dispatch_time_t t, int64_t d);
void dispatch_after(dispatch_time_t t, dispatch_queue_t q, dispatch_block_t b);
void dispatch_once(dispatch_once_t *t, dispatch_block_t b);

typedef enum : NSUInteger {
    NSEventModifierFlagShift = 1 << 17, NSEventModifierFlagControl = 1 << 18,
    NSEventModifierFlagOption = 1 << 19, NSEventModifierFlagCommand = 1 << 20,
} NSEventModifierFlags_;
typedef NSUInteger NSEventModifierFlags;
typedef enum : NSUInteger { NSEventTypeLeftMouseUp, NSEventTypeLeftMouseDown = 1, NSEventTypeRightMouseDown = 3, NSEventTypeMouseMoved = 5, NSEventTypeLeftMouseDragged = 6, NSEventTypeKeyDown = 10, NSEventTypeScrollWheel = 22, NSEventTypeOtherMouseDown = 25 } NSEventType;
typedef NSString *NSPasteboardType;
@interface NSResponder : NSObject
- (nullable id)validRequestorForSendType:(nullable NSPasteboardType)s returnType:(nullable NSPasteboardType)r;
@property(readonly) BOOL acceptsFirstResponder;
- (BOOL)becomeFirstResponder;
@end
@interface NSEvent : NSObject
@property(readonly) NSEventType type;
@property(readonly) NSEventModifierFlags modifierFlags;
@property(nullable, readonly, copy) NSString *charactersIgnoringModifiers;
@property(nullable, readonly, weak) NSWindow *window;
@property(readonly) NSPoint locationInWindow;
@property(class, readonly) NSUInteger pressedMouseButtons;
@end
@interface NSImage : NSObject
+ (nullable instancetype)imageWithSystemSymbolName:(NSString *)n accessibilityDescription:(nullable NSString *)d;
@property(getter=isTemplate) BOOL template;
@property NSSize size;
- (nullable instancetype)initWithData:(NSData *)d;
+ (NSImage *)imageWithSize:(NSSize)s flipped:(BOOL)f drawingHandler:(BOOL (^)(NSRect))h;
- (void)drawInRect:(NSRect)r;
@end
@interface NSBezierPath : NSObject
+ (NSBezierPath *)bezierPathWithRoundedRect:(NSRect)r xRadius:(CGFloat)x yRadius:(CGFloat)y;
- (void)addClip;
@end
extern NSString *const NSMenuItemImportFromDeviceIdentifier;
typedef enum : NSInteger { NSControlStateValueOff = 0, NSControlStateValueOn = 1 } NSControlStateValue;
@interface NSMenuItem : NSObject
+ (NSMenuItem *)separatorItem;
- (instancetype)initWithTitle:(NSString *)t action:(nullable SEL)a keyEquivalent:(NSString *)k;
@property(copy) NSString *title, *keyEquivalent;
@property(nullable, copy) NSString *identifier;
@property NSEventModifierFlags keyEquivalentModifierMask;
@property(nullable, weak) id target;
@property(nullable, strong) id representedObject;
@property NSInteger tag;
@property NSControlStateValue state;
@property(nullable, strong) NSImage *image;
@property(nullable, strong) NSMenu *submenu;
@end
@interface NSMenu : NSObject
- (instancetype)initWithTitle:(NSString *)t;
- (void)addItem:(NSMenuItem *)i;
@property(copy) NSArray<NSMenuItem *> *itemArray;
- (BOOL)popUpMenuPositioningItem:(nullable NSMenuItem *)i atLocation:(NSPoint)p inView:(nullable NSView *)v;
@end
@interface CALayer : NSObject
@property BOOL masksToBounds;
@property CGFloat cornerRadius;
@end
typedef struct CGPath *CGMutablePathRef; typedef const struct CGPath *CGPathRef;
typedef struct CGColor *CGColorRef; typedef struct CGColorSpace *CGColorSpaceRef; typedef const struct __CFString *CFStringRef;
extern const CFStringRef kCGColorSpaceLinearSRGB, kCGColorSpaceSRGB;
CGMutablePathRef CGPathCreateMutable(void);
void CGPathAddArc(CGMutablePathRef p, const void *_Nullable m, CGFloat x, CGFloat y, CGFloat r, CGFloat a, CGFloat b, bool clockwise);
void CGPathAddRelativeArc(CGMutablePathRef p, const void *_Nullable m, CGFloat x, CGFloat y, CGFloat r, CGFloat a, CGFloat d);
void CGPathRelease(CGPathRef _Nullable p);
CGColorSpaceRef _Nullable CGColorSpaceCreateWithName(CFStringRef n);
void CGColorSpaceRelease(CGColorSpaceRef _Nullable s);
CGColorRef _Nullable CGColorCreate(CGColorSpaceRef _Nullable s, const CGFloat *c);
void CGColorRelease(CGColorRef _Nullable c);
double CACurrentMediaTime(void);
typedef struct { float minimum, maximum, preferred; } CAFrameRateRange;
CAFrameRateRange CAFrameRateRangeMake(float minimum, float maximum, float preferred);
@interface CAAnimation : NSObject
@property CAFrameRateRange preferredFrameRateRange;
@property double duration, beginTime;
@property float repeatCount;
@property(getter=isRemovedOnCompletion) BOOL removedOnCompletion;
@end
@interface CABasicAnimation : CAAnimation
+ (instancetype)animationWithKeyPath:(nullable NSString *)k;
@property(nullable, strong) id fromValue, toValue;
@end
@interface CALayer ()
+ (instancetype)layer;
@property NSRect frame;
@property CGFloat contentsScale;
@property(nullable, strong) id contents;
- (BOOL)contentsAreFlipped;
- (double)convertTime:(double)t fromLayer:(nullable CALayer *)l;
- (void)addSublayer:(CALayer *)l;
- (void)addAnimation:(CAAnimation *)a forKey:(nullable NSString *)k;
@end
extern NSString *const kCALineCapRound;
@interface CAShapeLayer : CALayer
@property(nullable) CGPathRef path;
@property(nullable) CGColorRef fillColor, strokeColor;
@property CGFloat lineWidth;
@property(copy) NSString *lineCap;
@end
@interface CATransaction : NSObject
+ (void)begin;
+ (void)commit;
+ (void)setDisableActions:(BOOL)f;
@end
typedef enum : NSInteger { NSWindowAbove = 1 } NSWindowOrderingMode;
enum { NSViewMinYMargin = 8 };
enum { NSAlignAllEdgesNearest = 0xF0000 };
@protocol NSMenuItemValidation <NSObject>
- (BOOL)validateMenuItem:(NSMenuItem *)item;
@end
@protocol NSDraggingSource;
@interface NSDraggingSession : NSObject
@property(readonly) NSPasteboard *draggingPasteboard;
@end
@interface NSDraggingItem : NSObject
- (instancetype)initWithPasteboardWriter:(id)w;
- (void)setDraggingFrame:(NSRect)f contents:(nullable id)c;
@end
@interface NSView : NSResponder
- (instancetype)initWithFrame:(NSRect)f;
@property(nullable, readonly) NSWindow *window;
@property(copy) NSArray<__kindof NSView *> *subviews;
@property NSRect frame, bounds;
@property(getter=isHidden) BOOL hidden;
@property BOOL wantsLayer;
@property(nullable, strong) CALayer *layer;
@property NSUInteger autoresizingMask;
@property(nullable, assign) NSView *nextKeyView;
@property(readonly) BOOL canBecomeKeyView, isFlipped;
@property(readonly) NSSize fittingSize;
- (void)setFrameSize:(NSSize)s;
- (void)setBoundsSize:(NSSize)s;
- (nullable NSView *)hitTest:(NSPoint)p;
@property CGFloat alphaValue;
- (BOOL)isAccessibilityElement;
- (void)setAccessibilityLabel:(nullable NSString *)l;
- (NSPoint)convertPoint:(NSPoint)p fromView:(nullable NSView *)v;
- (NSRect)backingAlignedRect:(NSRect)r options:(unsigned long long)o;
- (BOOL)isDescendantOf:(NSView *)v;
- (void)setAccessibilityChildren:(nullable NSArray *)c;
- (void)addSubview:(NSView *)v;
- (void)addSubview:(NSView *)v positioned:(NSWindowOrderingMode)m relativeTo:(nullable NSView *)o;
- (void)removeFromSuperview;
- (void)registerForDraggedTypes:(NSArray<NSString *> *)t;
- (void)unregisterDraggedTypes;
- (NSDraggingSession *)beginDraggingSessionWithItems:(NSArray<NSDraggingItem *> *)i event:(NSEvent *)e source:(id<NSDraggingSource>)s;
@end
@interface NSWindow : NSResponder
@property(nullable, strong) __kindof NSView *contentView;
@property(nullable, readonly, weak) NSResponder *firstResponder;
@property(readonly) NSPoint mouseLocationOutsideOfEventStream;
- (BOOL)makeFirstResponder:(nullable NSResponder *)r;
@property(readonly) NSRect frame;
@property(readonly) CGFloat backingScaleFactor;
- (NSRect)contentRectForFrameRect:(NSRect)r;
- (BOOL)setFrameUsingName:(NSString *)n;
- (BOOL)setFrameAutosaveName:(NSString *)n;
@end
@interface NSScrollView : NSView
@property(nullable, strong) __kindof NSView *documentView;
@end
typedef NSString *NSAppearanceName;
extern NSAppearanceName const NSAppearanceNameAqua, NSAppearanceNameDarkAqua;
@interface NSAppearance : NSObject
- (nullable NSAppearanceName)bestMatchFromAppearancesWithNames:(NSArray<NSAppearanceName> *)n;
@end
@protocol NSApplicationDelegate <NSObject>
@end
@interface NSApplication : NSResponder
@property(readonly, strong) NSAppearance *effectiveAppearance;
@property(nullable, readonly, strong) NSEvent *currentEvent;
- (void)setMainMenu:(nullable NSMenu *)m;
- (void)setWindowsMenu:(nullable NSMenu *)m;
@property(nullable, strong) NSMenu *helpMenu, *servicesMenu;
@end
extern NSApplication *_Null_unspecified NSApp;
extern NSString *const NSWorkspaceAccessibilityDisplayOptionsDidChangeNotification;
@interface NSWorkspace : NSObject
@property(class, readonly, strong) NSWorkspace *sharedWorkspace;
@property(readonly, strong) NSNotificationCenter *notificationCenter;
@property(readonly) BOOL accessibilityDisplayShouldReduceMotion, accessibilityDisplayShouldIncreaseContrast, accessibilityDisplayShouldReduceTransparency;
- (NSImage *)iconForContentType:(UTType *)t;
@end
@interface UTType : NSObject
+ (nullable instancetype)typeWithIdentifier:(NSString *)i;
@end
@interface NSStatusBarButton : NSView
@property(nullable, strong) NSImage *image;
@property(copy) NSString *title;
@property(nullable, copy) NSString *toolTip;
@end
@interface NSStatusItem : NSObject
@property(nullable, readonly, strong) NSStatusBarButton *button;
@property(nullable, strong) NSMenu *menu;
@end
enum { NSVariableStatusItemLength = -1 };
@interface NSStatusBar : NSObject
@property(class, readonly, strong) NSStatusBar *systemStatusBar;
- (NSStatusItem *)statusItemWithLength:(CGFloat)l;
- (void)removeStatusItem:(NSStatusItem *)i;
@end
typedef enum : NSUInteger { NSDragOperationNone = 0, NSDragOperationCopy = 1 } NSDragOperation;
typedef enum : NSInteger { NSDraggingContextOutsideApplication = 0 } NSDraggingContext;
extern NSString *const NSPasteboardTypeFileURL, *const NSPasteboardURLReadingFileURLsOnlyKey;
@interface NSPasteboardItem : NSObject
- (nullable NSPasteboardType)availableTypeFromArray:(NSArray<NSPasteboardType> *)t;
- (nullable NSData *)dataForType:(NSPasteboardType)t;
@end
typedef enum : NSUInteger { NSPasteboardWritingPromised = 1 << 9 } NSPasteboardWritingOptions;
@protocol NSServicesMenuRequestor <NSObject>
@end
@interface NSPasteboard : NSObject
@property(nullable, readonly, copy) NSArray<NSPasteboardItem *> *pasteboardItems;
@property(readonly) NSInteger changeCount;
- (NSInteger)clearContents;
- (nullable NSPasteboardType)availableTypeFromArray:(NSArray<NSPasteboardType> *)t;
- (nullable NSArray *)readObjectsForClasses:(NSArray<Class> *)c options:(nullable NSDictionary *)o;
@end
@protocol NSDraggingInfo <NSObject>
@property(readonly) NSPoint draggingLocation;
@property(readonly) NSPasteboard *draggingPasteboard;
@property(nullable, readonly) id draggingSource;
@end
@protocol NSDraggingSource <NSObject>
- (NSDragOperation)draggingSession:(NSDraggingSession *)s sourceOperationMaskForDraggingContext:(NSDraggingContext)c;
@end
@class NSFilePromiseProvider;
@protocol NSFilePromiseProviderDelegate <NSObject>
- (NSString *)filePromiseProvider:(NSFilePromiseProvider *)p fileNameForType:(NSString *)t;
- (void)filePromiseProvider:(NSFilePromiseProvider *)p writePromiseToURL:(NSURL *)u completionHandler:(void (^)(NSError *_Nullable))h;
@end
@interface NSFilePromiseProvider : NSObject
- (instancetype)initWithFileType:(NSString *)t delegate:(id<NSFilePromiseProviderDelegate>)d;
@property(nullable, strong) id userInfo;
@property(copy) NSString *fileType;
- (NSArray<NSPasteboardType> *)writableTypesForPasteboard:(NSPasteboard *)b;
- (NSPasteboardWritingOptions)writingOptionsForType:(NSPasteboardType)t pasteboard:(NSPasteboard *)b;
- (nullable id)pasteboardPropertyListForType:(NSPasteboardType)t;
@end
@interface NSDate : NSObject
@end
@interface NSTimeZone : NSObject
@property(class, readonly, copy) NSTimeZone *localTimeZone;
@end
@interface NSDateComponents : NSObject
@property NSInteger era, year, month, day;
@end
typedef enum : NSUInteger { NSCalendarUnitEra = 2, NSCalendarUnitYear = 4, NSCalendarUnitMonth = 8, NSCalendarUnitDay = 16 } NSCalendarUnit;
extern NSString *const NSCalendarIdentifierGregorian;
@interface NSCalendar : NSObject
+ (nullable NSCalendar *)calendarWithIdentifier:(NSString *)i;
@property(copy) NSTimeZone *timeZone;
- (NSDateComponents *)components:(NSCalendarUnit)u fromDate:(NSDate *)d;
- (nullable NSDate *)dateFromComponents:(NSDateComponents *)c;
@end
enum { NSDatePickerStyleTextField = 2, NSDatePickerElementFlagYearMonthDay = 0xE0 };
@interface NSDatePicker : NSView
@property NSUInteger datePickerStyle, datePickerElements;
@property(nullable, copy) NSCalendar *calendar;
@property(nullable, copy) NSTimeZone *timeZone;
@property(getter=isBezeled) BOOL bezeled;
@property BOOL drawsBackground;
@property(copy) NSDate *dateValue;
@property(nullable, weak) id target;
@property(nullable) SEL action;
@end
typedef struct CGContext *CGContextRef; typedef struct CGImage *CGImageRef;
enum { kCGImageAlphaPremultipliedLast = 1, kCGImageAlphaPremultipliedFirst = 2, kCGBitmapByteOrder32Little = 2 << 12 };
CGColorSpaceRef CGColorSpaceCreateDeviceRGB(void);
CGContextRef _Nullable CGBitmapContextCreate(void *_Nullable d, size_t w, size_t h, size_t bits, size_t row, CGColorSpaceRef s, uint32_t info);
void CGContextSetRGBFillColor(CGContextRef _Nullable c, CGFloat r, CGFloat g, CGFloat b, CGFloat a);
void CGContextFillRect(CGContextRef _Nullable c, NSRect r);
NSRect CGRectMake(CGFloat x, CGFloat y, CGFloat w, CGFloat h);
CGImageRef _Nullable CGBitmapContextCreateImage(CGContextRef _Nullable c);
void CGImageRelease(CGImageRef _Nullable i);
void CGContextRelease(CGContextRef _Nullable c);
void CGContextScaleCTM(CGContextRef _Nullable c, CGFloat x, CGFloat y);
void CGContextSetShouldSmoothFonts(CGContextRef _Nullable c, bool on);
void CGContextSetTextPosition(CGContextRef _Nullable c, CGFloat x, CGFloat y);
#define CF_RETURNS_RETAINED __attribute__((cf_returns_retained))
typedef const struct __attribute__((objc_bridge(NSAttributedString))) __CFAttributedString *CFAttributedStringRef;
typedef const struct __CTLine *CTLineRef;
CTLineRef CTLineCreateWithAttributedString(CFAttributedStringRef s);
double CTLineGetTypographicBounds(CTLineRef l, CGFloat *_Nullable a, CGFloat *_Nullable d, CGFloat *_Nullable g);
void CTLineDraw(CTLineRef l, CGContextRef _Nullable c);
extern NSString *const NSFontAttributeName, *const NSForegroundColorAttributeName;
extern const CGFloat NSFontWeightRegular;
@interface NSFont : NSObject
+ (NSFont *)monospacedDigitSystemFontOfSize:(CGFloat)s weight:(CGFloat)w;
@property(readonly) CGFloat ascender, descender;
@end
@interface NSColor : NSObject
+ (nullable NSColor *)colorWithCGColor:(CGColorRef)c;
@property(class, readonly, strong) NSColor *labelColor;
@end
@interface NSAttributedString : NSObject
- (instancetype)initWithString:(NSString *)s attributes:(nullable NSDictionary<NSString *, id> *)a;
@end
@interface NSString (Countdown)
+ (instancetype)stringWithFormat:(NSString *)f, ...;
@end
extern NSString *const kCAAnimationDiscrete, *const kCAAnimationLinear;
@interface CAKeyframeAnimation : CAAnimation
+ (instancetype)animationWithKeyPath:(nullable NSString *)k;
@property(nullable, copy) NSArray *values;
@property(nullable, copy) NSArray<NSNumber *> *keyTimes;
@property(copy) NSString *calculationMode;
@end
void CFRelease(const void *_Nonnull o);
@interface NSNumber (Countdown)
+ (NSNumber *)numberWithFloat:(float)f;
@end
@interface NSDate (Countdown)
+ (instancetype)date;
@property(readonly) double timeIntervalSince1970;
@end
@interface NSWorkspace (Countdown)
@property(readonly, getter=isVoiceOverEnabled) BOOL voiceOverEnabled;
@end
@interface NSNotificationCenter (Countdown)
@property(class, readonly, strong) NSNotificationCenter *defaultCenter;
@end
extern NSString *const NSWorkspaceDidWakeNotification, *const NSSystemClockDidChangeNotification;
@interface CAAnimationGroup : CAAnimation
+ (instancetype)animation;
@property(nullable, copy) NSArray<CAAnimation *> *animations;
@end
void CGPathMoveToPoint(CGMutablePathRef p, const void *_Nullable m, CGFloat x, CGFloat y);
void CGPathAddQuadCurveToPoint(CGMutablePathRef p, const void *_Nullable m, CGFloat cx, CGFloat cy, CGFloat x, CGFloat y);
enum { NSTextInsertionIndicatorDisplayModeAutomatic = 0, NSTextInsertionIndicatorDisplayModeHidden = 1, NSTextInsertionIndicatorDisplayModeVisible = 2 };
@interface NSTextInsertionIndicator : NSView
@property NSInteger displayMode;
@property(null_resettable, strong) NSColor *color;
@end
@interface NSView (Caret)
- (NSRect)convertRect:(NSRect)r fromView:(nullable NSView *)v;
@end
@interface NSWindow (Caret)
@property(readonly, getter=isKeyWindow) BOOL keyWindow;
@end
@interface NSControl : NSView
@property BOOL enabled;
@property(copy) NSString *stringValue;
@end
@interface NSButton : NSControl
@property(copy) NSString *keyEquivalent;
@property BOOL hasDestructiveAction;
@end
typedef NSInteger NSModalResponse;
enum { NSModalResponseStop = -1000, NSAlertFirstButtonReturn = 1000 };
@protocol NSTextFieldDelegate <NSObject>
@end
@interface NSTextField : NSControl
@property(nullable, copy) NSString *placeholderString;
@property(nullable, weak) id<NSTextFieldDelegate> delegate;
- (void)controlTextDidChange:(NSNotification *)n;
@end
@interface NSAlert : NSObject
@property(copy) NSString *messageText, *informativeText;
@property(nullable, strong) NSView *accessoryView;
@property(readonly, copy) NSArray<NSButton *> *buttons;
@property(readonly, strong) NSWindow *window;
- (NSButton *)addButtonWithTitle:(NSString *)t;
- (void)beginSheetModalForWindow:(NSWindow *)w completionHandler:(void (^_Nullable)(NSModalResponse code))h;
@end
@interface NSWindow (Alert)
@property(nullable, readonly, strong) NSWindow *attachedSheet;
@property(nullable, weak) NSView *initialFirstResponder;
- (void)endSheet:(NSWindow *)w returnCode:(NSModalResponse)c;
@end
@interface NSArray<T> (Subscript)
- (T)objectAtIndexedSubscript:(NSUInteger)i;
@end
#pragma clang assume_nonnull end
