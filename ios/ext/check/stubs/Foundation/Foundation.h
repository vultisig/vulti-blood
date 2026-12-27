// NOT Apple's header: what ios/ext uses beside ios/ui_shell/check/stubs, written by hand after Apple's documentation, for names and types alone.
#pragma once
#include_next <Foundation/Foundation.h>
#ifndef API_AVAILABLE
#define API_AVAILABLE(...) __attribute__((availability(__VA_ARGS__)))
#undef API_AVAILABLE
#define VB_AV_ios(v) __attribute__((availability(ios, introduced = v)))
#define API_AVAILABLE(x) VB_AV_##x
#endif
extern dispatch_queue_t dispatch_get_global_queue(long c, unsigned long f); extern void dispatch_async(dispatch_queue_t q, void (^b)(void));
enum { QOS_CLASS_USER_INITIATED = 0x19 };
@protocol NSSecureCoding <NSObject> @end
@interface NSError : NSObject + (instancetype)errorWithDomain:(NSString *)d code:(NSInteger)c userInfo:(NSDictionary *)u; @end
@interface NSURL : NSObject <NSSecureCoding> @property(readonly) NSString *path, *absoluteString; @property(readonly) NSURL *URLByDeletingLastPathComponent; - (NSURL *)URLByAppendingPathComponent:(NSString *)p; @end
@interface NSFileManager : NSObject @property(class, readonly) NSFileManager *defaultManager; - (NSURL *)containerURLForSecurityApplicationGroupIdentifier:(NSString *)g; @end
@interface NSBundle (Ext) @property(readonly) NSURL *bundleURL; - (id)objectForInfoDictionaryKey:(NSString *)k; @end
@interface NSString (Ext) - (instancetype)initWithData:(NSData *)d encoding:(NSStringEncoding)e; @property(readonly) int intValue; @end
@interface NSArray<__covariant T> (Ext) - (BOOL)containsObject:(T)o; - (NSString *)componentsJoinedByString:(NSString *)s; @end
@interface NSMutableArray<T> (Ext) + (instancetype)array; @end
@interface NSDictionary<__covariant K, __covariant V> (Ext) @property(readonly) NSArray<V> *allValues; @end
@interface NSMutableDictionary<K, V> (Ext) + (instancetype)dictionary; @end
@interface NSNumber (Ext) @property(readonly) BOOL boolValue; @property(readonly) int intValue; @property(readonly) NSInteger integerValue; @property(readonly) unsigned long long unsignedLongLongValue; + (NSNumber *)numberWithInteger:(NSInteger)v; + (NSNumber *)numberWithLong:(long)v; @end
@interface NSData (Ext) + (instancetype)data; + (instancetype)dataWithContentsOfURL:(NSURL *)u; @end
@interface NSMutableData (Ext) + (instancetype)dataWithLength:(NSUInteger)n; - (void)appendBytes:(const void *)b length:(NSUInteger)n; - (void)appendData:(NSData *)d; @end
@interface NSJSONSerialization : NSObject + (id)JSONObjectWithData:(NSData *)d options:(NSUInteger)o error:(id *)e; @end
@interface NSTimer : NSObject + (NSTimer *)scheduledTimerWithTimeInterval:(NSTimeInterval)t repeats:(BOOL)r block:(void (^)(NSTimer *t))b; - (void)invalidate; @end
@interface NSItemProvider : NSObject - (BOOL)hasItemConformingToTypeIdentifier:(NSString *)t; - (void)loadItemForTypeIdentifier:(NSString *)t options:(NSDictionary *)o completionHandler:(void (^)(id<NSSecureCoding> item, NSError *e))h; @end
@interface NSExtensionItem : NSObject @property(copy) NSArray<NSItemProvider *> *attachments; @end
@interface NSExtensionContext : NSObject @property(readonly) NSArray *inputItems; - (void)completeRequestReturningItems:(NSArray *)i completionHandler:(void (^)(BOOL expired))h; - (void)cancelRequestWithError:(NSError *)e; @end
@interface NSIndexPath : NSObject <NSCopying> @end
