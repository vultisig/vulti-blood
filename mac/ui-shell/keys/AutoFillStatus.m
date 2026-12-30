#import <AuthenticationServices/AuthenticationServices.h>
#import <AppKit/AppKit.h>
#import "no_driver.c"
#import "TestGroup.h"

@interface VBAutoFillStatus : NSObject
@end
@implementation VBAutoFillStatus
+ (BOOL)vbPrepareGroup {
    if (![NSBundle.mainBundle.bundleIdentifier isEqual:@"org.vulti.blood.lab"]) return YES;
    return VBUpgradeGroup([NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/Vulti Blood Lab"]) != nil;
}
static int state;
static BOOL pending;
static NSTimeInterval next;
+ (void)vbPairingDisplay:(BOOL)on {
    static id lease;
    NSProcessInfo *process = NSProcessInfo.processInfo;
    if (on && !lease) {
        lease = [process beginActivityWithOptions:(NSActivityIdleDisplaySleepDisabled |
                                                   NSActivityIdleSystemSleepDisabled)
                                           reason:@"Pairing Vulti devices"];
    } else if (!on && lease) {
        [process endActivity:lease];
        lease = nil;
    }
}
+ (int)vbProviderState {
    NSBundle *app = NSBundle.mainBundle;
    NSURL *url = [app.builtInPlugInsURL URLByAppendingPathComponent:@"VultiAutoFill.appex"];
    if (![[NSBundle bundleWithURL:url].bundleIdentifier isEqual:[app.bundleIdentifier stringByAppendingString:@".autofill"]]) return -1;
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (!pending && now >= next) {
        pending = YES;
        next = now + 2;
        [ASCredentialIdentityStore.sharedStore getCredentialIdentityStoreStateWithCompletion:^(ASCredentialIdentityStoreState *s) {
            dispatch_async(dispatch_get_main_queue(), ^{ state = s.enabled ? 1 : 2; pending = NO; });
        }];
    }
    return state;
}
+ (void)vbEnableProvider {
    static BOOL asked;
    if (asked) {
        [ASSettingsHelper openCredentialProviderAppSettingsWithCompletionHandler:nil];
        return;
    }
    asked = YES;
    [ASSettingsHelper requestToTurnOnCredentialProviderExtensionWithCompletionHandler:^(BOOL enabled) {
        dispatch_async(dispatch_get_main_queue(), ^{ next = 0; state = enabled ? 1 : 2; });
    }];
}
@end
