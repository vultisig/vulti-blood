// NOT Apple's: what WatchSeam.m uses, from Apple's documentation (Foundation.h here says what that proves).
#pragma once
#include <Foundation/Foundation.h>
typedef NS_ENUM(NSInteger, CBManagerState) { CBManagerStateUnknown = 0, CBManagerStateResetting, CBManagerStateUnsupported, CBManagerStateUnauthorized, CBManagerStatePoweredOff, CBManagerStatePoweredOn };
extern NSString *const CBAdvertisementDataServiceUUIDsKey;
@interface CBUUID : NSObject <NSCopying> + (CBUUID *)UUIDWithData:(NSData *)d; @end
typedef NS_ENUM(NSInteger, CBManagerAuthorization) { CBManagerAuthorizationNotDetermined = 0, CBManagerAuthorizationRestricted, CBManagerAuthorizationDenied, CBManagerAuthorizationAllowedAlways };
@interface CBManager : NSObject @property(nonatomic, readonly) CBManagerState state; @property(class, nonatomic, readonly) CBManagerAuthorization authorization; @end
extern NSString *const CBCentralManagerOptionShowPowerAlertKey;
@protocol CBCentralManagerDelegate;
@interface CBCentralManager : CBManager
- (instancetype)initWithDelegate:(id<CBCentralManagerDelegate>)d queue:(dispatch_queue_t)q options:(NSDictionary<NSString *, id> *)o;
@end
@class CBCentralManager;
@protocol CBCentralManagerDelegate <NSObject>
@required
- (void)centralManagerDidUpdateState:(CBCentralManager *)c;
@end
@protocol CBPeripheralManagerDelegate;
@interface CBPeripheralManager : CBManager
- (instancetype)initWithDelegate:(id<CBPeripheralManagerDelegate>)d queue:(dispatch_queue_t)q;
- (void)startAdvertising:(NSDictionary<NSString *, id> *)a;
- (void)stopAdvertising;
@end
@protocol CBPeripheralManagerDelegate <NSObject>
@required
- (void)peripheralManagerDidUpdateState:(CBPeripheralManager *)p;
@end
