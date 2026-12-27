// The iPhone's AutoFill with no Swift: the class of apple/AutoFill/CredentialProviderViewController.swift. It decides nothing: iOS's questions become calls
// (the Mac AutoFill's, mac/ui-shell/extensions/fill/fill_ext.blood, and sheet_ext.blood for "save this password"), Panel.m shows what they say, and an end is
// iOS's answer. It opens no vault. Every fill is after a Face ID of its own, so nothing is ever given without the panel.
#define __STDC_WANT_LIB_EXT1__ 1
#import "Panel.h"
#import <AuthenticationServices/AuthenticationServices.h>
#include <string.h>

enum { EndCancel = 1, EndNoLogin, EndFailed, EndExists, EndPassword, EndCode, EndSignedIn, EndSaved };

@interface VultiAutoFill : ASCredentialProviderViewController
@end
@implementation VultiAutoFill {
    NSString *_rpId;
    NSData *_hash;
}
/// A one-time code's field shows the sheet at the size that is asked for here; with none it is as high as its Cancel button.
- (void)viewDidLoad { [super viewDidLoad]; self.preferredContentSize = CGSizeMake(390, 560); }
- (void)refuse:(ASExtensionErrorCode)code { [self.extensionContext cancelRequestWithError:[NSError errorWithDomain:ASExtensionErrorDomain code:code userInfo:nil]]; }

// ------------------------------------------------------------- what iOS asks

- (void)prepareCredentialListForServiceIdentifiers:(NSArray<ASCredentialServiceIdentifier *> *)ids { [self open:1 site:ids.firstObject.identifier rpId:nil user:nil handle:nil hash:nil keys:nil]; }
- (void)prepareOneTimeCodeCredentialListForServiceIdentifiers:(NSArray<ASCredentialServiceIdentifier *> *)ids API_AVAILABLE(ios(18.0)) { [self open:2 site:ids.firstObject.identifier rpId:nil user:nil handle:nil hash:nil keys:nil]; }
/// A sign-in that takes a passkey or a password.
- (void)prepareCredentialListForServiceIdentifiers:(NSArray<ASCredentialServiceIdentifier *> *)ids requestParameters:(ASPasskeyCredentialRequestParameters *)p {
    [self open:3 site:ids.firstObject.identifier ?: p.relyingPartyIdentifier rpId:p.relyingPartyIdentifier user:nil handle:nil hash:p.clientDataHash keys:p.allowedCredentials];
}
/// One that iOS lists, which the person picked: a passkey is that one, for its site.
- (void)prepareInterfaceToProvideCredentialForRequest:(id<ASCredentialRequest>)request {
    if ([(id)request isKindOfClass:ASPasskeyCredentialRequest.class] && [(id)request.credentialIdentity isKindOfClass:ASPasskeyCredentialIdentity.class]) {
        ASPasskeyCredentialIdentity *key = (ASPasskeyCredentialIdentity *)request.credentialIdentity;
        [self open:4 site:nil rpId:key.relyingPartyIdentifier user:nil handle:nil hash:((ASPasskeyCredentialRequest *)request).clientDataHash keys:@[ key.credentialID ]];
        return;
    }
    int32_t kind = 1;
    if (@available(iOS 18.0, *)) { if (request.type == ASCredentialRequestTypeOneTimeCode) kind = 2; }
    [self open:kind site:request.credentialIdentity.serviceIdentifier.identifier rpId:nil user:nil handle:nil hash:nil keys:nil];
}
- (void)provideCredentialWithoutUserInteractionForRequest:(id<ASCredentialRequest>)request { [self refuse:ASExtensionErrorCodeUserInteractionRequired]; }
- (void)performPasskeyRegistrationWithoutUserInteractionIfPossible:(ASPasskeyCredentialRequest *)request API_AVAILABLE(ios(18.0)) { [self refuse:ASExtensionErrorCodeUserInteractionRequired]; }

- (void)prepareInterfaceForPasskeyRegistration:(id<ASCredentialRequest>)request {
    ASPasskeyCredentialRequest *r = [(id)request isKindOfClass:ASPasskeyCredentialRequest.class] ? (ASPasskeyCredentialRequest *)request : nil;
    ASPasskeyCredentialIdentity *key = [(id)r.credentialIdentity isKindOfClass:ASPasskeyCredentialIdentity.class] ? (ASPasskeyCredentialIdentity *)r.credentialIdentity : nil;
    if (key == nil || ![r.supportedAlgorithms containsObject:@(ASCOSEAlgorithmIdentifierES256)]) { [self refuse:ASExtensionErrorCodeFailed]; return; }
    NSMutableArray<NSData *> *had = [NSMutableArray array];
    if (@available(iOS 18.0, *)) { for (ASAuthorizationPlatformPublicKeyCredentialDescriptor *d in r.excludedCredentials) [had addObject:d.credentialID]; }
    [self open:5 site:nil rpId:key.relyingPartyIdentifier user:key.userName handle:key.userHandle hash:r.clientDataHash keys:had];
}

/// A save is the Add form: the person looks at it and confirms.
- (void)performSavePasswordRequestWithoutUserInteractionIfPossible:(ASSavePasswordRequest *)request API_AVAILABLE(ios(26.2)) { [self refuse:ASExtensionErrorCodeUserInteractionRequired]; }
- (void)prepareInterfaceForSavePasswordRequest:(ASSavePasswordRequest *)request API_AVAILABLE(ios(26.2)) {
    ASCredentialServiceIdentifier *service = request.serviceIdentifier;
    NSData *s = VultiUTF8(service.identifier), *u = VultiUTF8(request.credential.user), *p = VultiUTF8(request.credential.password), *f = VultiFolder(), *l = VultiLanguage(), *w = VultiWords(l);
    uint64_t h = vulti_sheet_save(VultiBytes(s), s.length, service.type == ASCredentialServiceIdentifierTypeURL, VultiBytes(u), u.length, VultiBytes(p), p.length, VultiBytes(f), f.length, VultiBytes(l), l.length, VultiBytes(w), w.length);
    __weak VultiAutoFill *me = self;
    VultiShow([[VultiPanel alloc] initWithCalls:&VultiSheetCalls handle:h ended:^(uint64_t sheet, BOOL whole) {
        if (whole && vulti_sheet_over(sheet) == 2) [me.extensionContext completeSavePasswordRequestWithCompletionHandler:nil];
        else [me refuse:whole ? ASExtensionErrorCodeUserCanceled : ASExtensionErrorCodeFailed];
    }], self);
}

// ------------------------------------------------------------- between iOS and Blood

- (void)open:(int32_t)kind site:(NSString *)site rpId:(NSString *)rpId user:(NSString *)user handle:(NSData *)handle hash:(NSData *)hash keys:(NSArray<NSData *> *)keys {
    _rpId = rpId; _hash = hash;
    NSMutableData *list = [NSMutableData data];
    // Each its length in four bytes, the least first, which is how an iPhone has them.
    for (NSData *k in keys) { uint32_t n = (uint32_t)k.length; [list appendBytes:&n length:4]; [list appendData:k]; }
    NSData *s = VultiUTF8(site), *r = VultiUTF8(rpId), *u = VultiUTF8(user), *f = VultiFolder(), *l = VultiLanguage(), *w = VultiWords(l);
    uint64_t h = vulti_fill_open(kind, VultiBytes(s), s.length, VultiBytes(r), r.length, VultiBytes(u), u.length, VultiBytes(handle), handle.length, VultiBytes(hash), hash.length, VultiBytes(list), list.length,
                                 VultiBytes(f), f.length, VultiBytes(l), l.length, VultiBytes(w), w.length);
    __weak VultiAutoFill *me = self;
    VultiShow([[VultiPanel alloc] initWithCalls:&VultiFlowCalls handle:h ended:^(uint64_t flow, BOOL whole) { if (whole) [me give:flow]; else [me refuse:ASExtensionErrorCodeFailed]; }], self);
}

/// Part `n` of an end; nil: there is none.
static NSMutableData *part(uint64_t end, uint64_t n) {
    int64_t size = vulti_fill_part(end, n, NULL, 0);
    if (size < 1) return nil;
    NSMutableData *d = [NSMutableData dataWithLength:(NSUInteger)size - 1];
    return size > 1 && vulti_fill_part(end, n, d.mutableBytes, d.length) != size ? nil : d;
}
static NSString *said(uint64_t end, uint64_t n) {
    NSMutableData *d = part(end, n);
    NSString *s = d == nil ? nil : [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
    if (d.length > 0) memset_s(d.mutableBytes, d.length, 0, d.length);
    return s;
}

- (void)give:(uint64_t)flow {
    uint64_t end = vulti_fill_end(flow);
    ASCredentialProviderExtensionContext *context = self.extensionContext;
    NSString *rpId = _rpId; NSData *hash = _hash;
    // Listed first: iOS may end this process as soon as the request is completed.
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        vulti_fill_listed(end);
        dispatch_async(dispatch_get_main_queue(), ^{
            int64_t kind = vulti_fill_part(end, 0, NULL, 0);
            ASExtensionErrorCode no = ASExtensionErrorCodeFailed;
            BOOL given = NO;
            if (kind == EndPassword) {
                NSString *user = said(end, 1), *password = said(end, 2);
                if (user != nil && password != nil) { given = YES; [context completeRequestWithSelectedCredential:[ASPasswordCredential credentialWithUser:user password:password] completionHandler:nil]; }
            } else if (kind == EndCode) {
                NSString *code = said(end, 1);
                if (@available(iOS 18.0, *)) { if (code != nil) { given = YES; [context completeOneTimeCodeRequestWithSelectedCredential:[ASOneTimeCodeCredential credentialWithCode:code] completionHandler:nil]; } }
            } else if (kind == EndSignedIn) {
                NSData *key = part(end, 1), *handle = part(end, 2), *data = part(end, 3), *signature = part(end, 4);
                if (key != nil && handle != nil && data != nil && signature != nil && hash != nil) {
                    given = YES;
                    [context completeAssertionRequestWithSelectedPasskeyCredential:[ASPasskeyAssertionCredential credentialWithUserHandle:handle relyingParty:rpId signature:signature clientDataHash:hash
                                                                                                                       authenticatorData:data credentialID:key] completionHandler:nil];
                }
            } else if (kind == EndSaved) {
                NSData *key = part(end, 1), *attestation = part(end, 2);
                if (key != nil && attestation != nil && hash != nil) {
                    given = YES;
                    [context completeRegistrationRequestWithSelectedPasskeyCredential:[ASPasskeyRegistrationCredential credentialWithRelyingParty:rpId clientDataHash:hash credentialID:key
                                                                                                                                 attestationObject:attestation] completionHandler:nil];
                }
            } else if (kind == EndCancel) no = ASExtensionErrorCodeUserCanceled;
            else if (kind == EndNoLogin) no = ASExtensionErrorCodeCredentialIdentityNotFound;
            else if (kind == EndExists) { if (@available(iOS 18.0, *)) no = ASExtensionErrorCodeMatchedExcludedCredential; }
            vulti_fill_forget(end);
            if (!given) [context cancelRequestWithError:[NSError errorWithDomain:ASExtensionErrorDomain code:no userInfo:nil]];
        });
    });
}
@end
