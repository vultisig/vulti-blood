// NOT Apple's header: only what AutoFill.m names, written by hand, so that clang can read AutoFill.m where there is no Xcode (syntax.sh). It finds a slip of
// the pen, a wrong count of arguments, a missing case. It proves nothing about macOS: only Xcode's own headers do.
#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
size_t strlen(const char *);
typedef signed char BOOL; typedef long NSInteger; typedef unsigned long NSUInteger; typedef double CGFloat; typedef double NSTimeInterval; typedef float NSLayoutPriority;
#define YES ((BOOL)1)
#define NO ((BOOL)0)
#define nil ((void *)0)
typedef struct { CGFloat x, y; } NSPoint; typedef struct { CGFloat width, height; } NSSize; typedef struct { NSPoint origin; NSSize size; } NSRect; typedef struct { NSUInteger location, length; } NSRange;
NSRect NSMakeRect(CGFloat, CGFloat, CGFloat, CGFloat); NSSize NSMakeSize(CGFloat, CGFloat); NSRange NSMakeRange(NSUInteger, NSUInteger); NSUInteger NSMaxRange(NSRange); uint32_t NSSwapHostIntToLittle(uint32_t);
int strcmp(const char *, const char *); int memset_s(void *, size_t, int, size_t);
#if !__has_builtin(strlcpy)
size_t strlcpy(char *, const char *, size_t);
#endif
typedef struct NSZone NSZone; typedef struct { unsigned long state; id __unsafe_unretained *itemsPtr; unsigned long *mutationsPtr; unsigned long extra[5]; } NSFastEnumerationState;
@protocol NSObject - (BOOL)isEqual:(id)o; - (BOOL)isKindOfClass:(Class)c; @end
@protocol NSCopying @end
@protocol NSFastEnumeration - (NSUInteger)countByEnumeratingWithState:(NSFastEnumerationState *)s objects:(id __unsafe_unretained [])b count:(NSUInteger)n; @end
__attribute__((objc_root_class)) @interface NSObject <NSObject>
+ (instancetype)alloc; - (instancetype)init; + (Class)class; - (void)dealloc; - (id)copy;
@end
@class NSData, NSArray<T>, NSURL, NSCoder;
@interface NSString : NSObject <NSCopying>
@property (readonly) NSUInteger length;
+ (instancetype)stringWithFormat:(NSString *)f, ... __attribute__((format(__NSString__, 1, 2))); + (instancetype)stringWithUTF8String:(const char *)s;
- (NSData *)dataUsingEncoding:(NSUInteger)e; - (instancetype)initWithData:(NSData *)d encoding:(NSUInteger)e; - (BOOL)hasSuffix:(NSString *)s;
@end
@interface NSConstantString : NSString @end
enum { NSUTF8StringEncoding = 4 };
@interface NSNumber : NSObject
@property (readonly) BOOL boolValue; @property (readonly) int intValue; @property (readonly) unsigned long long unsignedLongLongValue;
+ (NSNumber *)numberWithLong:(long)n; + (NSNumber *)numberWithInt:(int)n; + (NSNumber *)numberWithInteger:(NSInteger)n;
@end
@interface NSData : NSObject <NSCopying>
@property (readonly) NSUInteger length; @property (readonly) const void *bytes; + (instancetype)data; + (instancetype)dataWithContentsOfURL:(NSURL *)u;
@end
@interface NSMutableData : NSData
@property (readonly) void *mutableBytes; + (instancetype)dataWithLength:(NSUInteger)n; - (void)appendBytes:(const void *)b length:(NSUInteger)n; - (void)appendData:(NSData *)d;
@end
@interface NSArray<__covariant T> : NSObject <NSCopying, NSFastEnumeration>
@property (readonly) NSUInteger count; @property (readonly) T firstObject; - (BOOL)containsObject:(T)o; - (NSString *)componentsJoinedByString:(NSString *)s;
+ (instancetype)arrayWithObjects:(const T __unsafe_unretained [])o count:(NSUInteger)n; - (NSArray<T> *)copy;
@end
@interface NSMutableArray<T> : NSArray<T> + (instancetype)array; + (instancetype)arrayWithObject:(T)o; - (void)addObject:(T)o; @end
@interface NSDictionary<K, V> : NSObject + (instancetype)dictionaryWithObjects:(const V __unsafe_unretained [])o forKeys:(const K __unsafe_unretained [])k count:(NSUInteger)n; - (V)objectForKeyedSubscript:(K)k; @end
@interface NSURL : NSObject @property (readonly) NSString *path, *pathExtension; @property (readonly) NSURL *URLByDeletingLastPathComponent; - (NSURL *)URLByAppendingPathComponent:(NSString *)c; @end
@interface NSError : NSObject + (instancetype)errorWithDomain:(NSString *)d code:(NSInteger)c userInfo:(NSDictionary *)u; @end
@interface NSBundle : NSObject @property (class, readonly) NSBundle *mainBundle; @property (readonly) NSURL *bundleURL; - (id)objectForInfoDictionaryKey:(NSString *)k; - (NSURL *)URLForResource:(NSString *)n withExtension:(NSString *)e subdirectory:(NSString *)s; @end
@interface NSFileManager : NSObject @property (class, readonly) NSFileManager *defaultManager; - (NSURL *)containerURLForSecurityApplicationGroupIdentifier:(NSString *)g; @end
@interface NSLocale : NSObject @property (class, readonly) NSArray<NSString *> *preferredLanguages; @end
@interface NSJSONSerialization : NSObject + (id)JSONObjectWithData:(NSData *)d options:(NSUInteger)o error:(NSError **)e; @end
@interface NSTimer : NSObject - (void)invalidate; + (NSTimer *)scheduledTimerWithTimeInterval:(NSTimeInterval)s repeats:(BOOL)r block:(void (^)(NSTimer *t))b; @end
@interface NSNotification : NSObject @end
typedef NSObject *dispatch_queue_t; enum { QOS_CLASS_USER_INITIATED = 0x19 };
dispatch_queue_t dispatch_get_global_queue(long, unsigned long); dispatch_queue_t dispatch_get_main_queue(void); void dispatch_async(dispatch_queue_t, void (^)(void));

typedef NSString *NSAppearanceName;
extern NSAppearanceName const NSAppearanceNameAqua, NSAppearanceNameDarkAqua;
@interface NSAppearance : NSObject - (NSAppearanceName)bestMatchFromAppearancesWithNames:(NSArray<NSAppearanceName> *)n; @end
@interface NSColor : NSObject
+ (NSColor *)colorWithSRGBRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a;
+ (NSColor *)colorWithName:(NSString *)n dynamicProvider:(NSColor * (^)(NSAppearance *))p;
@property (class, readonly) NSColor *labelColor, *secondaryLabelColor, *systemOrangeColor, *systemRedColor, *systemBlueColor, *controlAccentColor;
@end
typedef NSString *NSFontTextStyle; extern NSFontTextStyle const NSFontTextStyleCaption1, NSFontTextStyleCallout, NSFontTextStyleTitle3, NSFontTextStyleBody, NSFontTextStyleHeadline;
typedef CGFloat NSFontWeight; extern const NSFontWeight NSFontWeightSemibold, NSFontWeightRegular;
@interface NSFont : NSObject @property (readonly) CGFloat pointSize; + (NSFont *)preferredFontForTextStyle:(NSFontTextStyle)s options:(NSDictionary *)o; + (NSFont *)systemFontOfSize:(CGFloat)s weight:(NSFontWeight)w; @end
@interface NSImageSymbolConfiguration : NSObject + (instancetype)configurationWithPointSize:(CGFloat)s weight:(NSFontWeight)w; @end
@interface NSImage : NSObject + (instancetype)imageWithSystemSymbolName:(NSString *)n accessibilityDescription:(NSString *)d; - (NSImage *)imageWithSymbolConfiguration:(NSImageSymbolConfiguration *)c; @end
typedef enum : NSInteger { NSLayoutConstraintOrientationHorizontal, NSLayoutConstraintOrientationVertical } NSLayoutConstraintOrientation;
typedef enum : NSInteger { NSUserInterfaceLayoutOrientationHorizontal, NSUserInterfaceLayoutOrientationVertical } NSUserInterfaceLayoutOrientation;
typedef enum : NSInteger { NSLayoutAttributeLeading = 5, NSLayoutAttributeCenterY = 10 } NSLayoutAttribute;
static const NSLayoutPriority NSLayoutPriorityRequired = 1000, NSLayoutPriorityDefaultLow = 250;
@interface NSLayoutConstraint : NSObject @property BOOL active; + (void)activateConstraints:(NSArray<NSLayoutConstraint *> *)c; @end
@interface NSLayoutAnchor : NSObject - (NSLayoutConstraint *)constraintEqualToAnchor:(NSLayoutAnchor *)a; - (NSLayoutConstraint *)constraintEqualToAnchor:(NSLayoutAnchor *)a constant:(CGFloat)c; - (NSLayoutConstraint *)constraintLessThanOrEqualToAnchor:(NSLayoutAnchor *)a constant:(CGFloat)c; @end
@interface NSLayoutDimension : NSLayoutAnchor - (NSLayoutConstraint *)constraintEqualToConstant:(CGFloat)c; @end
@class NSWindow;
@interface NSResponder : NSObject - (void)cancelOperation:(id)sender; @end
@interface NSView : NSResponder
- (instancetype)initWithFrame:(NSRect)r; - (NSView *)hitTest:(NSPoint)p; - (void)addSubview:(NSView *)v; - (void)removeFromSuperview;
- (void)setContentHuggingPriority:(NSLayoutPriority)p forOrientation:(NSLayoutConstraintOrientation)o; - (void)setContentCompressionResistancePriority:(NSLayoutPriority)p forOrientation:(NSLayoutConstraintOrientation)o;
@property (readonly) BOOL isFlipped; @property (readonly) NSArray<NSView *> *subviews; @property (readonly) NSWindow *window; @property BOOL translatesAutoresizingMaskIntoConstraints;
@property (readonly) NSLayoutDimension *widthAnchor, *heightAnchor; @property (readonly) NSLayoutAnchor *leadingAnchor, *trailingAnchor, *topAnchor, *bottomAnchor, *centerYAnchor;
@property (getter=isAccessibilityElement) BOOL accessibilityElement; @property (copy) NSString *accessibilityLabel;
@end
@interface NSWindow : NSResponder - (BOOL)makeFirstResponder:(NSResponder *)r; @end
@interface NSText : NSView @property NSRange selectedRange; @end
typedef enum : NSUInteger { NSControlSizeSmall = 1 } NSControlSize; typedef enum : NSUInteger { NSLineBreakByTruncatingTail = 4 } NSLineBreakMode;
@interface NSCell : NSObject @property BOOL sendsActionOnEndEditing; @end
@interface NSTextFieldCell : NSCell @end
@interface NSControl : NSView @property (weak) id target; @property SEL action; @property (getter=isEnabled) BOOL enabled; @property (strong) NSFont *font; @property (copy) NSString *stringValue; @property (strong) NSCell *cell; @property NSControlSize controlSize; @property NSLineBreakMode lineBreakMode; - (NSText *)currentEditor; @end
typedef enum : NSUInteger { NSNoImage = 0 } NSCellImagePosition;
@interface NSButton : NSControl + (instancetype)buttonWithTitle:(NSString *)t target:(id)o action:(SEL)a; @property (getter=isBordered) BOOL bordered; @property NSCellImagePosition imagePosition; @property (copy) NSString *keyEquivalent; @end
@protocol NSTextFieldDelegate <NSObject> @optional - (void)controlTextDidChange:(NSNotification *)n; @end
typedef enum : NSUInteger { NSTextFieldRoundedBezel = 1 } NSTextFieldBezelStyle;
@interface NSTextField : NSControl + (instancetype)labelWithString:(NSString *)s; + (instancetype)wrappingLabelWithString:(NSString *)s; + (instancetype)textFieldWithString:(NSString *)s;
@property (copy) NSColor *textColor; @property (getter=isSelectable) BOOL selectable; @property CGFloat preferredMaxLayoutWidth; @property NSTextFieldBezelStyle bezelStyle; @property (getter=isAutomaticTextCompletionEnabled) BOOL automaticTextCompletionEnabled; @property (weak) id<NSTextFieldDelegate> delegate; @property (copy) NSString *placeholderString; @end
@interface NSImageView : NSControl + (instancetype)imageViewWithImage:(NSImage *)i; @property (copy) NSColor *contentTintColor; @end
@interface NSStackView : NSView + (instancetype)stackViewWithViews:(NSArray<NSView *> *)v; - (void)addArrangedSubview:(NSView *)v; @property NSUserInterfaceLayoutOrientation orientation; @property NSLayoutAttribute alignment; @property CGFloat spacing; @end
typedef enum : NSUInteger { NSProgressIndicatorStyleSpinning = 1 } NSProgressIndicatorStyle;
@interface NSProgressIndicator : NSView @property NSProgressIndicatorStyle style; @property NSControlSize controlSize; @property (getter=isDisplayedWhenStopped) BOOL displayedWhenStopped; - (void)startAnimation:(id)s; @end
@interface NSClipView : NSView @end
typedef enum : NSUInteger { NSNoBorder = 0 } NSBorderType;
@interface NSScrollView : NSView @property BOOL hasVerticalScroller, drawsBackground; @property NSBorderType borderType; @property (strong) NSView *documentView; @property (strong) NSClipView *contentView; @end
@interface NSExtensionContext : NSObject - (void)cancelRequestWithError:(NSError *)e; @end
@interface NSViewController : NSResponder - (void)loadView; @property (strong) NSView *view; @property NSSize preferredContentSize; @end
