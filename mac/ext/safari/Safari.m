// The Safari extension's native side: apple/SafariExtension/SafariWebExtensionHandler.swift with no Swift. Safari hands each message of the extension's to this
// class; Blood (blood/ext/safari) carries it to the app's socket in the app group's folder. The app is started when it does not answer, but never for what a
// page asks by itself. It holds no key and decides nothing. The texts are the Swift's.
#define __STDC_WANT_LIB_EXT1__ 1
#import <AppKit/AppKit.h>
#import <SafariServices/SafariServices.h>
#include "vulti_safari.h"

@interface VultiSafariHandler : NSObject <NSExtensionRequestHandling>
@end

static NSDictionary *failure(NSString *why) { return @{ @"ok": @NO, @"error": why }; }

/// The app that this extension is inside.
static NSURL *app(void) {
    NSURL *u = NSBundle.mainBundle.bundleURL.URLByDeletingLastPathComponent.URLByDeletingLastPathComponent.URLByDeletingLastPathComponent;
    return [u.pathExtension isEqualToString:@"app"] ? u : nil;
}

static NSDictionary *answer(id message) {
    if (message == nil || ![NSJSONSerialization isValidJSONObject:message]) return failure(@"unrecognised request");
    NSData *body = [NSJSONSerialization dataWithJSONObject:message options:0 error:nil];
    if (body == nil) return failure(@"unrecognised request");
    NSString *group = [NSBundle.mainBundle objectForInfoDictionaryKey:@"VultiAppGroup"];
    NSURL *folder = group == nil ? nil : [NSFileManager.defaultManager containerURLForSecurityApplicationGroupIdentifier:group];
    NSData *path = [[folder URLByAppendingPathComponent:@"safari.sock"].path dataUsingEncoding:NSUTF8StringEncoding];
    if (path == nil) return failure(@"Vulti app not found (no shared container)");
    // The largest frame. It is not kept between messages, and what was in it goes.
    size_t room = 1 << 20;
    uint8_t *out = malloc(room);
    if (out == NULL) return failure(@"Vulti app closed");
    int64_t (^ask)(void) = ^{ return vulti_safari_relay(path.bytes, path.length, body.bytes, body.length, out, room); };
    int64_t n = ask();
    NSURL *own = app();
    if (n <= -1000 && own != nil && vulti_safari_starts(body.bytes, body.length) == 1) {
        NSWorkspaceOpenConfiguration *how = [NSWorkspaceOpenConfiguration configuration];
        how.activates = NO;
        [NSWorkspace.sharedWorkspace openApplicationAtURL:own configuration:how completionHandler:nil];
        // By the clock that no date moves.
        uint64_t until = clock_gettime_nsec_np(CLOCK_UPTIME_RAW) + 20ull * NSEC_PER_SEC;
        while (n <= -1000 && clock_gettime_nsec_np(CLOCK_UPTIME_RAW) < until) { usleep(200000); n = ask(); }
    }
    NSDictionary *said = nil;
    if (n > 0 && n <= (int64_t)room) {
        id read = [NSJSONSerialization JSONObjectWithData:[NSData dataWithBytesNoCopy:out length:(NSUInteger)n freeWhenDone:NO] options:0 error:nil];
        if ([read isKindOfClass:NSDictionary.class]) said = read;
    }
    memset_s(out, room, 0, n > 0 ? (size_t)n : 0);
    free(out);
    if (said != nil) return said;
    if (n <= -1000) return failure([NSString stringWithFormat:@"Vulti app did not start (%s)", strerror((int)(-1000 - n))]);
    return failure(n == -1 ? @"Vulti app closed the connection" : @"Vulti app closed");
}

@implementation VultiSafariHandler
- (void)beginRequestWithExtensionContext:(NSExtensionContext *)context {
    NSExtensionItem *item = context.inputItems.firstObject;
    id message = item.userInfo[SFExtensionMessageKey];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSExtensionItem *out = [NSExtensionItem new];
        out.userInfo = @{ SFExtensionMessageKey: answer(message) };
        [context completeRequestReturningItems:@[ out ] completionHandler:nil];
    });
}
@end
