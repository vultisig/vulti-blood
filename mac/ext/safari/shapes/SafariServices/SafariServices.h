// NOT Apple's headers: only what Safari.m names beyond mac/ui-shell/extensions/fill/shapes, written by hand, so that clang can read it where there is no Xcode.
// It finds a slip of the pen and proves nothing about macOS.
#pragma once
#import <AppKit/AppKit.h>
void *malloc(size_t); void free(void *); int usleep(uint32_t); char *strerror(int); uint64_t clock_gettime_nsec_np(int);
enum { CLOCK_UPTIME_RAW = 8 };
#define NSEC_PER_SEC 1000000000ull
extern NSString *const SFExtensionMessageKey;
@interface NSString (More) - (BOOL)isEqualToString:(NSString *)s; @end
@interface NSNumber (More) + (NSNumber *)numberWithBool:(BOOL)b; @end
@interface NSData (More) + (instancetype)dataWithBytesNoCopy:(void *)b length:(NSUInteger)n freeWhenDone:(BOOL)f; @end
@interface NSMutableDictionary<K, V> : NSDictionary<K, V> @end
@interface NSJSONSerialization (More) + (BOOL)isValidJSONObject:(id)o; + (NSData *)dataWithJSONObject:(id)o options:(NSUInteger)n error:(NSError **)e; @end
@interface NSWorkspaceOpenConfiguration : NSObject + (instancetype)configuration; @property BOOL activates; @end
@interface NSWorkspace : NSObject @property (class, readonly) NSWorkspace *sharedWorkspace; - (void)openApplicationAtURL:(NSURL *)u configuration:(NSWorkspaceOpenConfiguration *)c completionHandler:(void (^)(id, NSError *))f; @end
@interface NSExtensionItem : NSObject @property (copy) NSDictionary *userInfo; + (instancetype)new; @end
@interface NSExtensionContext (More) @property (readonly, copy) NSArray *inputItems; - (void)completeRequestReturningItems:(NSArray *)i completionHandler:(void (^)(BOOL))f; @end
@protocol NSExtensionRequestHandling <NSObject> - (void)beginRequestWithExtensionContext:(NSExtensionContext *)c; @end
