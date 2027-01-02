// NOT Apple's: what WatchSeam.m uses, from Apple's documentation (Foundation.h here says what that proves).
#pragma once
#include <Foundation/Foundation.h>
typedef NS_ENUM(NSInteger, NIErrorCode) { NIErrorCodeUserDidNotAllow = -5884 };
typedef NS_ENUM(NSInteger, NINearbyObjectRemovalReason) { NINearbyObjectRemovalReasonTimeout, NINearbyObjectRemovalReasonPeerEnded };
@protocol NIDeviceCapability <NSObject> @property(nonatomic, readonly) BOOL supportsPreciseDistanceMeasurement; @end
@interface NIDiscoveryToken : NSObject <NSCopying, NSSecureCoding> @end
extern const float NINearbyObjectDistanceNotAvailable;
@interface NINearbyObject : NSObject @property(nonatomic, readonly) float distance; @end
@interface NIConfiguration : NSObject <NSCopying> @end
@interface NINearbyPeerConfiguration : NIConfiguration - (instancetype)initWithPeerToken:(NIDiscoveryToken *)t; @end
@protocol NISessionDelegate;
@interface NISession : NSObject
@property(class, nonatomic, readonly) id<NIDeviceCapability> deviceCapabilities;
@property(nonatomic, weak) id<NISessionDelegate> delegate;
@property(nonatomic, copy, readonly) NIDiscoveryToken *discoveryToken;
@property(nonatomic, copy, readonly) NIConfiguration *configuration;
- (void)runWithConfiguration:(NIConfiguration *)c;
- (void)invalidate;
@end
@protocol NISessionDelegate <NSObject>
@optional
- (void)session:(NISession *)s didUpdateNearbyObjects:(NSArray<NINearbyObject *> *)o;
- (void)sessionSuspensionEnded:(NISession *)s;
- (void)session:(NISession *)s didRemoveNearbyObjects:(NSArray<NINearbyObject *> *)o withReason:(NINearbyObjectRemovalReason)r;
- (void)session:(NISession *)s didInvalidateWithError:(NSError *)e;
@end
