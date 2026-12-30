// NOT Apple's: what WatchSeam.m uses, from Apple's documentation (Foundation.h here says what that proves).
#pragma once
#include <Foundation/Foundation.h>
typedef NS_ENUM(NSInteger, WCSessionActivationState) { WCSessionActivationStateNotActivated = 0, WCSessionActivationStateInactive = 1, WCSessionActivationStateActivated = 2 };
@protocol WCSessionDelegate;
@interface WCSession : NSObject
+ (BOOL)isSupported;
@property(class, readonly) WCSession *defaultSession;
@property(nonatomic, weak) id<WCSessionDelegate> delegate;
- (void)activateSession;
@property(readonly) WCSessionActivationState activationState;
@property(readonly, getter=isPaired) BOOL paired;
@property(readonly, getter=isWatchAppInstalled) BOOL watchAppInstalled;
@property(readonly, getter=isReachable) BOOL reachable;
- (void)sendMessageData:(NSData *)d replyHandler:(void (^)(NSData *r))r errorHandler:(void (^)(NSError *e))e;
@end
@protocol WCSessionDelegate <NSObject>
@required
- (void)session:(WCSession *)s activationDidCompleteWithState:(WCSessionActivationState)a error:(NSError *)e;
- (void)sessionDidBecomeInactive:(WCSession *)s;
- (void)sessionDidDeactivate:(WCSession *)s;
@optional
- (void)sessionWatchStateDidChange:(WCSession *)s;
- (void)sessionReachabilityDidChange:(WCSession *)s;
- (void)session:(WCSession *)s didReceiveMessageData:(NSData *)d replyHandler:(void (^)(NSData *r))r;
@end
