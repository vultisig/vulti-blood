// The Safari extension's native side with no Swift: apple/SafariExtension/SafariWebExtensionHandler.swift, as the smallest
// class that can answer. Blood (blood/ui_ext) carries the message to the app's socket. A test: it does not start the app,
// and its socket is its own (safari-probe.sock).
#import <Foundation/Foundation.h>
#import <SafariServices/SafariServices.h>
#include "ui_ext.h"

@interface VultiSafariHandler : NSObject <NSExtensionRequestHandling>
@end

static NSDictionary *VultiFailure(NSString *why) { return @{ @"ok": @NO, @"error": why }; }

static NSDictionary *VultiAnswer(id message) {
    if (message == nil || ![NSJSONSerialization isValidJSONObject:message]) return VultiFailure(@"unrecognised request");
    NSData *body = [NSJSONSerialization dataWithJSONObject:message options:0 error:nil];
    NSString *group = [NSBundle.mainBundle objectForInfoDictionaryKey:@"VultiAppGroup"];
    NSURL *folder = group ? [NSFileManager.defaultManager containerURLForSecurityApplicationGroupIdentifier:group] : nil;
    NSData *path = [[folder URLByAppendingPathComponent:@"safari-probe.sock"].path dataUsingEncoding:NSUTF8StringEncoding];
    if (body == nil || path == nil) return VultiFailure(@"no shared folder");
    NSMutableData *reply = [NSMutableData dataWithLength:1 << 20];
    int64_t n = vultix_relay(path.bytes, path.length, body.bytes, body.length, reply.mutableBytes, reply.length);
    NSDictionary *answer = nil;
    // 0 is a trap in Blood: no answer, like the failures below it.
    if (n > 0 && n <= (int64_t)reply.length) {
        id read = [NSJSONSerialization JSONObjectWithData:[reply subdataWithRange:NSMakeRange(0, (NSUInteger)n)] options:0 error:nil];
        if ([read isKindOfClass:NSDictionary.class]) answer = read;
    }
    // Room for the largest answer: what was in it goes now.
    [reply resetBytesInRange:NSMakeRange(0, reply.length)];
    return answer ?: VultiFailure(n == -1 ? @"Vulti app did not start" : @"Vulti app closed");
}

@implementation VultiSafariHandler
- (void)beginRequestWithExtensionContext:(NSExtensionContext *)context {
    NSExtensionItem *item = context.inputItems.firstObject;
    id message = item.userInfo[SFExtensionMessageKey];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSExtensionItem *out = [NSExtensionItem new];
        out.userInfo = @{ SFExtensionMessageKey: VultiAnswer(message) };
        [context completeRequestReturningItems:@[ out ] completionHandler:nil];
    });
}
@end
