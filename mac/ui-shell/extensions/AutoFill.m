// An AutoFill provider with no Swift: the class of apple/MacAutoFill/CredentialProviderViewController.swift, as small as one
// can be. It opens no vault and no keychain. Blood (blood/ui_ext) offers one made-up login, for pages of this Mac (localhost)
// only; the person presses Fill or Cancel. Everything else is refused.
#import <AppKit/AppKit.h>
#import <AuthenticationServices/AuthenticationServices.h>
#include "ui_ext.h"

@interface VultiAutoFill : ASCredentialProviderViewController
@property (nonatomic, copy) NSString *site;
@end

@implementation VultiAutoFill

- (void)loadView {
    self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 380, 120)];
    self.preferredContentSize = NSMakeSize(380, 120);
}

- (void)refuse:(ASExtensionErrorCode)code {
    [self.extensionContext cancelRequestWithError:[NSError errorWithDomain:ASExtensionErrorDomain code:code userInfo:nil]];
}

- (void)cancel:(id)sender { [self refuse:ASExtensionErrorCodeUserCanceled]; }

/// The login Blood has for the page, nil for none and for a trap.
- (NSArray<NSString *> *)login {
    NSData *site = [self.site dataUsingEncoding:NSUTF8StringEncoding];
    uint8_t made[256] = {0};
    if (site.length == 0) return nil;
    int64_t n = vultix_test_login(site.bytes, site.length, made, sizeof made);
    if (n <= 0 || n > (int64_t)sizeof made) return nil;
    NSString *both = [[NSString alloc] initWithBytes:made length:(NSUInteger)n encoding:NSUTF8StringEncoding];
    memset_s(made, sizeof made, 0, sizeof made);
    NSArray<NSString *> *parts = [both componentsSeparatedByString:@"\n"];
    return parts.count == 2 ? parts : nil;
}

- (void)fill:(id)sender {
    NSArray<NSString *> *login = [self login];
    if (login == nil) { [self refuse:ASExtensionErrorCodeCredentialIdentityNotFound]; return; }
    ASPasswordCredential *c = [ASPasswordCredential credentialWithUser:login[0] password:login[1]];
    [self.extensionContext completeRequestWithSelectedCredential:c completionHandler:nil];
}

- (void)showFor:(NSString *)site {
    self.site = site;
    BOOL has = [self login] != nil;
    NSTextField *words = [NSTextField wrappingLabelWithString:has ? @"Vulti Blood test: a made-up login" : @"Vulti Blood test: nothing for this site"];
    NSButton *cancel = [NSButton buttonWithTitle:@"Cancel" target:self action:@selector(cancel:)];
    NSButton *fill = [NSButton buttonWithTitle:@"Fill" target:self action:@selector(fill:)];
    fill.enabled = has;
    words.frame = NSMakeRect(20, 60, 340, 40);
    cancel.frame = NSMakeRect(170, 15, 90, 32);
    fill.frame = NSMakeRect(270, 15, 90, 32);
    for (NSView *v in self.view.subviews.copy) [v removeFromSuperview];
    for (NSView *v in @[ words, cancel, fill ]) [self.view addSubview:v];
}

- (void)prepareCredentialListForServiceIdentifiers:(NSArray<ASCredentialServiceIdentifier *> *)serviceIdentifiers {
    [self showFor:serviceIdentifiers.firstObject.identifier ?: @""];
}

/// Nothing is listed with the system, so neither of these should be asked. Never without the person.
- (void)prepareInterfaceToProvideCredentialForRequest:(id<ASCredentialRequest>)request {
    [self refuse:ASExtensionErrorCodeCredentialIdentityNotFound];
}
- (void)provideCredentialWithoutUserInteractionForRequest:(id<ASCredentialRequest>)request {
    [self refuse:ASExtensionErrorCodeUserInteractionRequired];
}
@end
