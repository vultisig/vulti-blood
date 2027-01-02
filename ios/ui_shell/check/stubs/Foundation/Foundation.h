// NOT Apple's. What the host uses of Foundation, UIKit and QuartzCore, declared from memory so that a machine without Xcode finds
// misspelt names, wrong types and missing methods in it. It proves nothing about the real SDK: only a Mac does (check.sh).
#pragma once
#include <stdarg.h>
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
#include <string.h>
#include <stdlib.h>
#include <math.h>
#define nil ((id)0)
#define YES ((BOOL)1)
#define NO ((BOOL)0)
typedef bool BOOL;
typedef long NSInteger;
typedef unsigned long NSUInteger;
typedef double CGFloat, NSTimeInterval, CFTimeInterval;
#define NSNotFound ((NSInteger)0x7fffffffffffffffL)
#define NSUIntegerMax (~0ul)
#define NS_ENUM(t, n) enum n : t n; enum n : t
#define NS_OPTIONS(t, n) enum n : t n; enum n : t
#define MIN(a, b) ({ __typeof__(a) _a = (a); __typeof__(b) _b = (b); _a < _b ? _a : _b; })
#define MAX(a, b) ({ __typeof__(a) _a = (a); __typeof__(b) _b = (b); _a > _b ? _a : _b; })
#define _Null _Null_unspecified
@class NSString, NSData, NSArray<T>, NSDictionary<K, V>, NSNumber, NSDate, NSURL, NSBundle, NSMethodSignature;
typedef struct { NSUInteger location, length; } NSRange;
static inline NSRange NSMakeRange(NSUInteger a, NSUInteger n) { NSRange r = { a, n }; return r; }
static inline NSUInteger NSMaxRange(NSRange r) { return r.location + r.length; }
static inline BOOL NSEqualRanges(NSRange a, NSRange b) { return a.location == b.location && a.length == b.length; }
typedef struct { CGFloat x, y; } CGPoint;
typedef struct { CGFloat width, height; } CGSize;
typedef struct { CGPoint origin; CGSize size; } CGRect;
extern const CGRect CGRectZero; extern const CGSize CGSizeZero;
static inline CGPoint CGPointMake(CGFloat x, CGFloat y) { CGPoint p = { x, y }; return p; }
static inline CGSize CGSizeMake(CGFloat w, CGFloat h) { CGSize s = { w, h }; return s; }
static inline CGRect CGRectMake(CGFloat x, CGFloat y, CGFloat w, CGFloat h) { CGRect r = { { x, y }, { w, h } }; return r; }
CGFloat CGRectGetMaxY(CGRect); bool CGRectEqualToRect(CGRect, CGRect); bool CGSizeEqualToSize(CGSize, CGSize);
@protocol NSObject
- (BOOL)isEqual:(id)o;
- (BOOL)isKindOfClass:(Class)c;
- (Class)class;
@end
__attribute__((objc_root_class))
@interface NSObject <NSObject>
+ (instancetype)alloc;
+ (instancetype)new;
+ (Class)class;
- (instancetype)init;
- (id)copy;
- (id)mutableCopy;
- (void)dealloc;
@end
typedef struct { unsigned long state; id __unsafe_unretained *itemsPtr; unsigned long *mutationsPtr; unsigned long extra[5]; } NSFastEnumerationState;
@protocol NSCopying @end
@protocol NSCoding @end
@protocol NSSecureCoding <NSCoding> @end
typedef NS_ENUM(NSUInteger, NSStringEncoding) { NSUTF8StringEncoding = 4 };
typedef NS_ENUM(NSInteger, NSComparisonResult) { NSOrderedAscending = -1L, NSOrderedSame, NSOrderedDescending };
@interface NSString : NSObject <NSCopying>
@property(readonly) NSUInteger length;
@property(readonly) const char *UTF8String;
- (instancetype)initWithBytes:(const void *)b length:(NSUInteger)n encoding:(NSStringEncoding)e;
+ (instancetype)stringWithUTF8String:(const char *)s;
+ (instancetype)stringWithFormat:(NSString *)f, ...;
- (instancetype)initWithFormat:(NSString *)f arguments:(va_list)a;
- (BOOL)isEqualToString:(NSString *)s;
- (NSUInteger)lengthOfBytesUsingEncoding:(NSStringEncoding)e;
- (BOOL)getBytes:(void *)b maxLength:(NSUInteger)m usedLength:(NSUInteger *)u encoding:(NSStringEncoding)e options:(NSUInteger)o range:(NSRange)r remainingRange:(NSRange *)l;
- (NSString *)substringToIndex:(NSUInteger)i;
- (NSString *)substringWithRange:(NSRange)r;
- (NSString *)stringByReplacingCharactersInRange:(NSRange)r withString:(NSString *)s;
- (NSString *)substringFromIndex:(NSUInteger)i;
- (NSData *)dataUsingEncoding:(NSStringEncoding)e;
- (NSRange)rangeOfString:(NSString *)s;
- (NSRange)rangeOfComposedCharacterSequenceAtIndex:(NSUInteger)i;
- (BOOL)hasPrefix:(NSString *)s;
- (NSArray<NSString *> *)componentsSeparatedByString:(NSString *)s;
@property(readonly) double doubleValue;
+ (instancetype)stringWithContentsOfFile:(NSString *)p encoding:(NSStringEncoding)e error:(id *)x;
@end
@interface NSAttributedString : NSObject
- (instancetype)initWithString:(NSString *)s attributes:(NSDictionary<NSString *, id> *)a;
@end
typedef NSString *NSAttributedStringKey;
@interface NSData : NSObject <NSCopying>
@property(readonly) const void *bytes;
@property(readonly) NSUInteger length;
+ (instancetype)dataWithBytes:(const void *)b length:(NSUInteger)n;
@end
@interface NSData (Empty) + (instancetype)data; @end
@interface NSMutableData : NSData
- (void)appendData:(NSData *)d;
@property(readonly) void *mutableBytes; - (void)resetBytesInRange:(NSRange)r; + (instancetype)dataWithLength:(NSUInteger)n;
@end
@interface NSNumber : NSObject <NSCopying>
@property(readonly) double doubleValue; @property(readonly) int intValue; @property(readonly) unsigned long long unsignedLongLongValue;
+ (NSNumber *)numberWithUnsignedLongLong:(unsigned long long)v; + (NSNumber *)numberWithUnsignedLong:(unsigned long)v; + (NSNumber *)numberWithBool:(BOOL)v; + (NSNumber *)numberWithInt:(int)v;
@end
@interface NSArray<__covariant T> : NSObject <NSCopying>
@property(readonly) NSUInteger count;
@property(readonly) T firstObject;
- (T)objectAtIndexedSubscript:(NSUInteger)i;
- (NSArray<T> *)arrayByAddingObject:(T)object;
- (NSUInteger)countByEnumeratingWithState:(NSFastEnumerationState *)s objects:(id __unsafe_unretained [])b count:(NSUInteger)n;
+ (instancetype)arrayWithObjects:(const T[])o count:(NSUInteger)n;
@end
@interface NSMutableArray<T> : NSArray<T>
+ (instancetype)arrayWithCapacity:(NSUInteger)n;
- (void)addObject:(T)o;
- (void)removeObjectAtIndex:(NSUInteger)i; - (void)removeObjectIdenticalTo:(T)o;
- (void)removeAllObjects;
@end
@interface NSDictionary<__covariant K, __covariant V> : NSObject <NSCopying>
- (V)objectForKeyedSubscript:(K)k;
+ (instancetype)dictionaryWithObjects:(const V[])o forKeys:(const id[])k count:(NSUInteger)n;
@end
@interface NSMutableDictionary<K, V> : NSDictionary<K, V>
+ (instancetype)dictionaryWithCapacity:(NSUInteger)n;
- (void)setObject:(V)o forKeyedSubscript:(K)k;
@end
@interface NSSet<__covariant T> : NSObject + (instancetype)setWithObject:(T)x;
- (NSUInteger)countByEnumeratingWithState:(NSFastEnumerationState *)s objects:(id __unsafe_unretained [])b count:(NSUInteger)n;
@property(readonly) NSUInteger count;
@property(readonly) T anyObject;
- (BOOL)containsObject:(T)o;
@end
@interface NSDate : NSObject + (instancetype)dateWithTimeIntervalSinceNow:(NSTimeInterval)t; @end
@interface NSThread : NSObject @property(class, readonly) BOOL isMainThread; @end
typedef NSString *NSNotificationName, *NSRunLoopMode;
extern NSRunLoopMode const NSRunLoopCommonModes;
@class NSOperationQueue;
@interface NSNotification : NSObject @property(readonly) NSDictionary *userInfo; @property(readonly) id object; @end
@interface NSNotificationCenter : NSObject
@property(class, readonly) NSNotificationCenter *defaultCenter;
- (void)addObserver:(id)o selector:(SEL)s name:(NSNotificationName)n object:(id)x;
- (id<NSObject>)addObserverForName:(NSNotificationName)n object:(id)x queue:(NSOperationQueue *)q usingBlock:(void (^)(NSNotification *n))b;
@end
@interface NSRunLoop : NSObject @property(class, readonly) NSRunLoop *mainRunLoop; @end
@interface NSLocale : NSObject @property(class, readonly) NSArray<NSString *> *preferredLanguages; @end
#define NSLocalizedString(key, comment) (key)
@interface NSBundle : NSObject @property(class, readonly) NSBundle *mainBundle; @property(readonly) NSString *resourcePath; @property(readonly) NSString *bundleIdentifier; @property(readonly) NSDictionary<NSString *, id> *infoDictionary; @end
NSString *NSHomeDirectory(void);
void NSLog(NSString *f, ...);
int memset_s(void *p, size_t n, int c, size_t k);
NSString *NSStringFromClass(Class c);
typedef struct dispatch_queue_s *dispatch_queue_t;
@protocol OS_dispatch_source @end
typedef NSObject<OS_dispatch_source> *dispatch_source_t;
typedef const struct dispatch_source_type_s *dispatch_source_type_t;
extern const struct dispatch_source_type_s _read_type;
#define DISPATCH_SOURCE_TYPE_READ (&_read_type)
dispatch_queue_t dispatch_get_main_queue(void);
dispatch_source_t dispatch_source_create(dispatch_source_type_t t, uintptr_t h, uintptr_t m, dispatch_queue_t q);
void dispatch_source_set_event_handler(dispatch_source_t s, void (^b)(void));
void dispatch_resume(id o);
@interface NSProcessInfo : NSObject @property(class, readonly) NSProcessInfo *processInfo; @property(readonly) NSDictionary<NSString *, NSString *> *environment; @end
typedef uint64_t dispatch_time_t;
#define DISPATCH_TIME_NOW 0ull
#define NSEC_PER_SEC 1000000000ull
#define NSEC_PER_MSEC 1000000ull
typedef enum { CLOCK_MONOTONIC_RAW = 4, CLOCK_UPTIME_RAW = 8 } clockid_t;
uint64_t clock_gettime_nsec_np(clockid_t c);
@interface NSTimer : NSObject
+ (NSTimer *)scheduledTimerWithTimeInterval:(NSTimeInterval)s repeats:(BOOL)r block:(void (^)(NSTimer *timer))b;
- (void)invalidate;
@property NSTimeInterval tolerance;
@end
dispatch_time_t dispatch_time(dispatch_time_t t, int64_t d);
void dispatch_async(dispatch_queue_t q, void (^b)(void));
void dispatch_after(dispatch_time_t t, dispatch_queue_t q, void (^b)(void));
Class NSClassFromString(NSString *n);
@interface NSError : NSObject @property(readonly) NSInteger code; @end
@interface NSKeyedArchiver : NSObject + (NSData *)archivedDataWithRootObject:(id)o requiringSecureCoding:(BOOL)y error:(NSError **)e; @end
@interface NSKeyedUnarchiver : NSObject + (id)unarchivedObjectOfClass:(Class)c fromData:(NSData *)d error:(NSError **)e; @end
@interface NSString (Main) - (NSString *)stringByAppendingString:(NSString *)s; @property(readonly, copy) NSString *lowercaseString; @end
@interface NSURL : NSObject @property(readonly) NSString *scheme, *host, *path, *absoluteString; @end
extern NSString *const NSUserActivityTypeBrowsingWeb;
@interface NSUserActivity : NSObject - (instancetype)initWithActivityType:(NSString *)t; @property(readonly) NSString *activityType; @property(copy) NSURL *webpageURL; @end
@interface NSURL (From) + (instancetype)URLWithString:(NSString *)s; @end
@interface NSDate (Now) @property(class, readonly, copy) NSDate *now, *date; @property(readonly) NSTimeInterval timeIntervalSince1970; @end
@interface NSNumber (Double) + (NSNumber *)numberWithDouble:(double)d; @end
@interface NSUUID : NSObject + (instancetype)UUID; @property(readonly, copy) NSString *UUIDString; @end
@interface NSString (FromData) - (instancetype)initWithData:(NSData *)d encoding:(NSStringEncoding)e; @end
