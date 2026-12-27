// NOT Apple's header: ios/ext uses of it what the Mac's AutoFill does (mac/ui-shell/extensions/fill/shapes), over UIKit, and "save this password" as developer.apple.com has it.
#pragma once
#import <UIKit/UIKit.h>
extern NSString *const ASExtensionErrorDomain;
typedef enum : NSInteger { ASExtensionErrorCodeFailed = 0, ASExtensionErrorCodeUserCanceled = 1, ASExtensionErrorCodeUserInteractionRequired = 100, ASExtensionErrorCodeCredentialIdentityNotFound = 101, ASExtensionErrorCodeMatchedExcludedCredential = 102 } ASExtensionErrorCode;
typedef enum : NSInteger { ASCredentialRequestTypePassword, ASCredentialRequestTypePasskeyAssertion, ASCredentialRequestTypePasskeyRegistration, ASCredentialRequestTypeOneTimeCode } ASCredentialRequestType;
typedef NSInteger ASCOSEAlgorithmIdentifier; static ASCOSEAlgorithmIdentifier const ASCOSEAlgorithmIdentifierES256 = -7;
@interface ASCredentialServiceIdentifier : NSObject @property (readonly) NSString *identifier; @end
@protocol ASCredentialIdentity <NSObject> @property (readonly) ASCredentialServiceIdentifier *serviceIdentifier; @end
@protocol ASCredentialRequest <NSObject> @property (readonly) ASCredentialRequestType type; @property (readonly) id<ASCredentialIdentity> credentialIdentity; @end
@interface ASPasskeyCredentialIdentity : NSObject <ASCredentialIdentity> @property (readonly) NSString *relyingPartyIdentifier, *userName; @property (readonly) NSData *credentialID, *userHandle; @end
@interface ASAuthorizationPlatformPublicKeyCredentialDescriptor : NSObject @property (readonly) NSData *credentialID; @end
@interface ASPasskeyCredentialRequest : NSObject <ASCredentialRequest> @property (readonly) NSData *clientDataHash; @property (readonly) NSArray<NSNumber *> *supportedAlgorithms; @property (readonly) NSArray<ASAuthorizationPlatformPublicKeyCredentialDescriptor *> *excludedCredentials; @end
@interface ASPasskeyCredentialRequestParameters : NSObject @property (readonly) NSString *relyingPartyIdentifier; @property (readonly) NSData *clientDataHash; @property (readonly) NSArray<NSData *> *allowedCredentials; @end
@interface ASPasswordCredential : NSObject + (instancetype)credentialWithUser:(NSString *)u password:(NSString *)p; @end
@interface ASOneTimeCodeCredential : NSObject + (instancetype)credentialWithCode:(NSString *)c; @end
@interface ASPasskeyAssertionCredential : NSObject + (instancetype)credentialWithUserHandle:(NSData *)h relyingParty:(NSString *)r signature:(NSData *)s clientDataHash:(NSData *)c authenticatorData:(NSData *)a credentialID:(NSData *)i; @end
@interface ASPasskeyRegistrationCredential : NSObject + (instancetype)credentialWithRelyingParty:(NSString *)r clientDataHash:(NSData *)c credentialID:(NSData *)i attestationObject:(NSData *)a; @end
@interface ASCredentialProviderExtensionContext : NSExtensionContext
- (void)completeRequestWithSelectedCredential:(ASPasswordCredential *)c completionHandler:(void (^)(BOOL expired))h; - (void)completeOneTimeCodeRequestWithSelectedCredential:(ASOneTimeCodeCredential *)c completionHandler:(void (^)(BOOL expired))h;
- (void)completeAssertionRequestWithSelectedPasskeyCredential:(ASPasskeyAssertionCredential *)c completionHandler:(void (^)(BOOL expired))h; - (void)completeRegistrationRequestWithSelectedPasskeyCredential:(ASPasskeyRegistrationCredential *)c completionHandler:(void (^)(BOOL expired))h;
@end
@interface ASCredentialProviderViewController : UIViewController
@property (readonly) ASCredentialProviderExtensionContext *extensionContext;
- (void)prepareCredentialListForServiceIdentifiers:(NSArray<ASCredentialServiceIdentifier *> *)i; - (void)prepareCredentialListForServiceIdentifiers:(NSArray<ASCredentialServiceIdentifier *> *)i requestParameters:(ASPasskeyCredentialRequestParameters *)p;
- (void)prepareOneTimeCodeCredentialListForServiceIdentifiers:(NSArray<ASCredentialServiceIdentifier *> *)i; - (void)prepareInterfaceToProvideCredentialForRequest:(id<ASCredentialRequest>)r; - (void)provideCredentialWithoutUserInteractionForRequest:(id<ASCredentialRequest>)r;
- (void)prepareInterfaceForPasskeyRegistration:(id<ASCredentialRequest>)r; - (void)performPasskeyRegistrationWithoutUserInteractionIfPossible:(ASPasskeyCredentialRequest *)r;
@end
typedef enum : NSInteger { ASCredentialServiceIdentifierTypeDomain, ASCredentialServiceIdentifierTypeURL } ASCredentialServiceIdentifierType;
@interface ASCredentialServiceIdentifier (Ext) @property (readonly) ASCredentialServiceIdentifierType type; @end
@interface ASPasswordCredential (Ext) @property (readonly) NSString *user, *password; @end
API_AVAILABLE(ios(26.2)) @interface ASSavePasswordRequest : NSObject @property (nonatomic, readonly) ASPasswordCredential *credential; @property (nonatomic, readonly) ASCredentialServiceIdentifier *serviceIdentifier; @end
@interface ASCredentialProviderExtensionContext (Ext) - (void)completeSavePasswordRequestWithCompletionHandler:(void (^)(BOOL expired))h API_AVAILABLE(ios(26.2)); @end
@interface ASCredentialProviderViewController (Ext) - (void)performSavePasswordRequestWithoutUserInteractionIfPossible:(ASSavePasswordRequest *)r API_AVAILABLE(ios(26.2)); - (void)prepareInterfaceForSavePasswordRequest:(ASSavePasswordRequest *)r API_AVAILABLE(ios(26.2)); @end
