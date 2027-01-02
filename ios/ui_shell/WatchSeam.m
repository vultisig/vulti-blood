// The iPhone's link with its Apple Watch and the two radios of the nearby check, for watch_host.blood: SystemLink.swift and the phone's half of
// DeviceRadio.swift of the released app 26.9, with their times. It decides nothing and opens nothing: the messages are sealed by Blood, and that one
// arrives says nothing about being near.
//
// Everything here is on the main thread. Blood is never called while it is at work: what it asks for is done after its event, and what comes while the
// view is at another event waits here in its order.
#import "WatchSeam.h"
#import <WatchConnectivity/WatchConnectivity.h>
#import <QuartzCore/QuartzCore.h>
#import <os/log.h>
#import "BloodApp.h"
#if !TARGET_OS_SIMULATOR
#import <CoreBluetooth/CoreBluetooth.h>
#import <NearbyInteraction/NearbyInteraction.h>
/// `NearCheck.limit` and half a second: how long this side keeps up a check.
static const double NearTime = 2.7;
#endif

// watch_host.blood's numbers.
enum { WatchState = 20, WatchHeard = 21, WatchSent = 22, WatchRanged = 23, WatchTime = 24, WatchSaw = 28 };
/// `SystemLink.send` waits so long for the other app's answer.
static const double AnswerWait = 10;
/// How long after this app came to the front, or the link went, the watch is still said to be coming: WatchConnectivity tells of it a moment late, and an
/// unlock waits for that (`LINKING`, d_watch.blood). Not longer: with its app closed each unlock would wait for nothing.
static const double ComingFor = 4;

static void after(double seconds, void (^then)(void)) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(seconds * NSEC_PER_SEC)), dispatch_get_main_queue(), then); }

@interface VBWatch : NSObject <WCSessionDelegate
#if !TARGET_OS_SIMULATOR
    , CBPeripheralManagerDelegate, CBCentralManagerDelegate, NISessionDelegate
#endif
>
@end

@implementation VBWatch {
    __weak BloodView *_view;
    BOOL _started;
    /// What waits for the view: a number and its bytes.
    NSMutableArray<NSNumber *> *_what;
    NSMutableArray<NSData *> *_bytes;
    BOOL _took, _resting;
    /// The message under way, by its number; 0: none.
    uint64_t _sent;
    /// The messages under way, the oldest first: a number, and then how it ended.
    NSMutableArray<NSMutableArray<NSNumber *> *> *_under;
    uint64_t _wait;
    /// Until when it may still come, on the system's clock; whether it could be reached; and whether Blood was told that it is coming.
    double _coming;
    BOOL _was, _told;
    /// What iOS said last of the paired watch: kept while the session is not active, for then nobody knows.
    uint8_t _pair;
    /// The ask that the watch was told of, and its way there; nil: none.
    NSString *_ask;
    WCSessionUserInfoTransfer *_asking;
#if !TARGET_OS_SIMULATOR
    CBPeripheralManager *_peripheral;
    /// Hears whether Bluetooth is on, once the person has allowed it, and never asks: for the state of the watch, locked too. And the one that asks, at a press.
    CBCentralManager *_radio, *_asks;
    CBUUID *_onAir;
    uint64_t _advertising;
    /// The user said no to Nearby Interactions: Bluetooth is left.
    BOOL _refused;
    /// What was last said of the distance, in cm; -1: nothing yet in this check.
    int _far;
#endif
}

+ (VBWatch *)one {
    static VBWatch *it;
    if (!it) it = [VBWatch new];
    return it;
}

// ------------------------------------------------------------------ to Blood

- (void)begin:(BloodView *)view {
    _view = view;
    _what = [NSMutableArray arrayWithCapacity:8];
    _bytes = [NSMutableArray arrayWithCapacity:8];
    _under = [NSMutableArray arrayWithCapacity:8];
    ++_wait;
    if (!WCSession.isSupported) return;
    if (!_started) {
        _started = YES;
        WCSession.defaultSession.delegate = self;
        // Not `DidBecomeActive`: Face ID's panel makes that too, so each unlock would begin it again.
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(came) name:UIApplicationWillEnterForegroundNotification object:nil];
    }
    [self came];
}

- (void)end { [self callOver:NO]; _view = nil; [_what removeAllObjects]; [_bytes removeAllObjects]; }
- (void)taken { _took = YES; }

- (void)put:(int32_t)what bytes:(NSData *)bytes {
    if (!_view) return;
#ifdef VB_DRIVE
    // The simulator's builds alone, for whoever checks the link there: numbers and sizes, never what is in a message.
    const uint8_t *b = bytes.bytes;
    NSLog(@"watch: %d, %lu bytes, first %d", (int)what, (unsigned long)bytes.length, bytes.length ? (int)b[0] : -1);
#endif
    [_what addObject:@(what)];
    [_bytes addObject:bytes];
    if (!_resting) [self give];
}

/// The view drops what comes while it is at an event (a system panel can run the loop inside one): the same again a moment later.
- (void)give {
    _resting = NO;
    while (_what.count) {
        BloodView *view = _view;
        if (!view.handle) { [self end]; return; }
        _took = NO;
        [view post:_what[0].intValue bytes:_bytes[0]];
        if (!_took) {
            _resting = YES;
            after(0.05, ^{ [self give]; });
            return;
        }
        [_what removeObjectAtIndex:0];
        [_bytes removeObjectAtIndex:0];
    }
}

// ------------------------------------------------------------------ the link

/// The other app is running and takes messages now.
- (BOOL)reachable { return WCSession.defaultSession.activationState == WCSessionActivationStateActivated && WCSession.defaultSession.isReachable; }

/// In front again. iOS let nothing of the app run since it was left, and the answer to the message that was under way then (the end of the session) may
/// never come: waited for, it held back every other one for up to ten seconds, while the watch went on saying "Ready" and an unlock gives up after three.
/// It counts as not arrived, now, and how the link stands is said anew.
- (void)came {
    NSUInteger n = _under.count;
    [_under removeAllObjects];
    for (; n; --n) [self sent:NO];
    // The first time, and again where iOS refused it: nothing else does it.
    if (WCSession.defaultSession.activationState != WCSessionActivationStateActivated) [WCSession.defaultSession activateSession];
    [self listen];
    [self comes];
    [self state];
}
- (void)comes {
    _coming = CACurrentMediaTime() + ComingFor;
    // Its time is over: an unlock that waits goes on.
    after(ComingFor + 0.05, ^{ if (self->_told) [self state]; });
}
- (void)state {
    WCSession *s = WCSession.defaultSession;
    BOOL on = s.activationState == WCSessionActivationStateActivated;
    BOOL there = self.reachable;
    if (_was && !there) [self comes];
    _was = there;
    // Before the session is active nobody knows whether a watch is paired.
    _told = !there && (!on || (s.isPaired && s.isWatchAppInstalled)) && CACurrentMediaTime() < _coming;
    // 2: paired; 4: Vulti is on it; 64: none is paired. None of the three: not known yet.
    if (on) _pair = s.isPaired ? (s.isWatchAppInstalled ? 6 : 2) : 64;
    // 32: Bluetooth is off. Not of a watch that is there all the same, by Wi-Fi. That an app may not use Bluetooth (16) is nothing to this link.
    uint8_t bits = (uint8_t)((there ? 1 : 0) | (_told ? 8 : 0) | _pair | (!there && self.dark ? 32 : 0));
#if TARGET_OS_SIMULATOR
    // A message takes over a second there: `Cosign.wait` of the released app.
    bits |= 128;
#endif
    NSMutableData *all = [NSMutableData dataWithBytes:&bits length:1];
    [all appendData:[UIDevice.currentDevice.name dataUsingEncoding:NSUTF8StringEncoding]];
    [self put:WatchState bytes:all];
}
/// Bluetooth is known to be off.
- (BOOL)dark {
#if TARGET_OS_SIMULATOR
    return NO;
#else
    return _radio.state == CBManagerStatePoweredOff;
#endif
}
- (void)listen {
#if !TARGET_OS_SIMULATOR
    // Made without that, it would be iOS's question for the permission.
    if (_radio || CBManager.authorization != CBManagerAuthorizationAllowedAlways) return;
    _radio = [[CBCentralManager alloc] initWithDelegate:self queue:dispatch_get_main_queue() options:@{ CBCentralManagerOptionShowPowerAlertKey: @NO }];
#endif
}
- (void)changed { dispatch_async(dispatch_get_main_queue(), ^{ [self state]; }); }

- (void)sent:(BOOL)ok {
    uint8_t b = ok;
    [self put:WatchSent bytes:[NSData dataWithBytes:&b length:1]];
}
/// Several at a time: the system delivers them in the order in which they were sent. One answer to each, the reply, an error, or none in ten seconds; Blood hears
/// them in that order too.
- (void)say:(NSData *)message {
    NSMutableArray<NSNumber *> *one = [NSMutableArray arrayWithCapacity:2];
    [one addObject:@(++_sent)];
    [_under addObject:one];
    void (^done)(BOOL) = ^(BOOL ok) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (one.count > 1) return;
            [one addObject:@(ok)];
            while (self->_under.count && self->_under[0].count > 1) {
                BOOL it = self->_under[0][1].intValue != 0;
                [self->_under removeObjectAtIndex:0];
                [self sent:it];
            }
        });
    };
    if (!self.reachable) { done(NO); return; }
    [WCSession.defaultSession sendMessageData:message replyHandler:^(NSData *reply) { (void)reply; done(YES); } errorHandler:^(NSError *error) { (void)error; done(NO); }];
    after(AnswerWait, ^{ done(NO); });
}

- (void)wait:(uint64_t)ms {
    uint64_t n = ++_wait;
    after((double)ms / 1000, ^{ if (self->_wait == n) [self put:WatchTime bytes:NSData.data]; });
}

/// The watch app is closed: messages reach it only while it is in front. A transfer wakes it, and it shows a notice (watch/notice/PhoneAsk.swift has the words of
/// this). Not sealed: so a number of its own, what for, and the time. It allows nothing; what the watch gives, it gives in the session, once it was tapped.
- (void)call:(BOOL)code number:(NSString *)number {
    WCSession *s = WCSession.defaultSession;
    [self callOver:NO];
    if (s.activationState != WCSessionActivationStateActivated || !s.isPaired || !s.isWatchAppInstalled) return;
    if (!number.length) return;
    _ask = number;
    // As for the watch's face: that wakes the app at once, some fifty times a day, where our complication is on it. iOS itself makes an ordinary transfer of it else.
    _asking = [s transferCurrentComplicationUserInfo:@{ @"t": @"asks", @"id": _ask, @"for": code ? @"code" : @"unlock", @"at": @(NSDate.date.timeIntervalSince1970) }];
}
/// Answered, given up, or its time is over. One that never left is taken back, and the watch hears of neither.
- (void)callOver:(BOOL)answered {
    if (!_ask) return;
    NSDictionary *over = @{ @"t": @"over", @"id": _ask };
    if (_asking.isTransferring) [_asking cancel];
    // An answered notice went with the press. One that nobody answered stands on the watch: it goes at once, by the same way as it came.
    else if (answered) [WCSession.defaultSession transferUserInfo:over];
    else [WCSession.defaultSession transferCurrentComplicationUserInfo:over];
    _ask = nil;
    _asking = nil;
}

// iOS calls these on a queue of its own, one at a time: the order holds on the main thread.
- (void)session:(WCSession *)session activationDidCompleteWithState:(WCSessionActivationState)state error:(NSError *)error {
    (void)session; (void)state;
    if (error) NSLog(@"Vulti Blood: watch link: %ld", (long)error.code);
    [self changed];
}
/// The notice is with the watch: a time for the log, no more.
- (void)session:(WCSession *)session didFinishUserInfoTransfer:(WCSessionUserInfoTransfer *)transfer error:(NSError *)error {
    (void)session;
    if (error) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (transfer != self->_asking) return;
        uint8_t b = 4;
        [self put:WatchSaw bytes:[NSData dataWithBytes:&b length:1]];
    });
}
- (void)sessionReachabilityDidChange:(WCSession *)session { (void)session; [self changed]; }
- (void)sessionWatchStateDidChange:(WCSession *)session { (void)session; [self changed]; }
- (void)sessionDidBecomeInactive:(WCSession *)session { (void)session; [self changed]; }
/// Another watch was switched to.
- (void)sessionDidDeactivate:(WCSession *)session { (void)session; [WCSession.defaultSession activateSession]; }
- (void)session:(WCSession *)session didReceiveMessageData:(NSData *)data replyHandler:(void (^)(NSData *))reply {
    (void)session;
    dispatch_async(dispatch_get_main_queue(), ^{ [self put:WatchHeard bytes:data]; reply(NSData.data); });
}

// ---------------------------------------------------------------- the radios

/// No app turns Bluetooth on. iOS has a question of its own, with a way to the switch; where that does not come, the app's page in Settings, so that the press does something.
- (void)bluetooth {
    void (^settings)(void) = ^{ [UIApplication.sharedApplication openURL:[NSURL URLWithString:UIApplicationOpenSettingsURLString] options:@{} completionHandler:nil]; };
#if TARGET_OS_SIMULATOR
    settings();
#else
    if (!self.dark) { settings(); return; }
    _asks = [[CBCentralManager alloc] initWithDelegate:self queue:dispatch_get_main_queue() options:@{ CBCentralManagerOptionShowPowerAlertKey: @YES }];
    // A question of the system's over the app makes it inactive.
    after(1, ^{
        self->_asks = nil;
        if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive && self.dark) settings();
    });
#endif
}

- (void)token:(NSData *)token of:(uint32_t)ask {
    uint8_t n[4] = { (uint8_t)ask, (uint8_t)(ask >> 8), (uint8_t)(ask >> 16), (uint8_t)(ask >> 24) };
    NSMutableData *all = [NSMutableData dataWithBytes:n length:4];
    [all appendData:token];
    [self put:WatchRanged bytes:all];
}

#if TARGET_OS_SIMULATOR
// The simulators have no radios. Only a simulator build has these.
- (void)advertise:(NSData *)token { (void)token; }
- (void)range:(NSData *)theirs of:(uint32_t)ask { (void)theirs; [self token:NSData.data of:ask]; }
#else
/// A token as the one service of an advertisement, no connection. The manager is made at its first use: that is when iOS asks for Bluetooth.
- (void)advertise:(NSData *)token {
    uint64_t n = ++_advertising;
    _onAir = [CBUUID UUIDWithData:token];
    if (_peripheral) [self startAdvertising];
    else _peripheral = [[CBPeripheralManager alloc] initWithDelegate:self queue:dispatch_get_main_queue()];
    after(NearTime, ^{
        // A later check's token stays on the air.
        if (self->_advertising != n || self->_peripheral.state != CBManagerStatePoweredOn) return;
        [self->_peripheral stopAdvertising];
        self->_onAir = nil;
    });
}
- (void)startAdvertising {
    CBManagerState state = _peripheral.state;
    if (_onAir && state != CBManagerStatePoweredOn && state != CBManagerStateUnknown && state != CBManagerStateResetting) [self saw:3 cm:0];
    if (!_onAir || _peripheral.state != CBManagerStatePoweredOn) return;
    [_peripheral stopAdvertising];
    [_peripheral startAdvertising:@{ CBAdvertisementDataServiceUUIDsKey: @[ _onAir ] }];
}
- (void)peripheralManagerDidUpdateState:(CBPeripheralManager *)peripheral {
    (void)peripheral;
    // The person may have allowed it just now.
    [self listen];
    [self startAdvertising];
}
/// It went on or off, or is known now.
- (void)centralManagerDidUpdateState:(CBCentralManager *)central { if (central == _radio) [self state]; }
/// For the page alone (`WATCH_SAW`): that the watch is near, the watch says.
- (void)saw:(uint8_t)what cm:(int)cm {
    uint8_t b[3] = { what, (uint8_t)cm, (uint8_t)(cm >> 8) };
    [self put:WatchSaw bytes:[NSData dataWithBytes:b length:what == 1 ? 3 : 1]];
}

/// Ranges with the watch for as long as its check lasts, whatever this side measures. No token of its own although it has UWB: no answer, and
/// the watch says "not near". Never Bluetooth then: a relay can pass that.
- (void)range:(NSData *)theirs of:(uint32_t)ask {
    if (!NISession.deviceCapabilities.supportsPreciseDistanceMeasurement || _refused) { [self token:NSData.data of:ask]; if (_refused) [self saw:2 cm:0]; return; }
    _far = -1;
    NISession *session = [NISession new];
    session.delegate = self;
    NSData *mine = session.discoveryToken ? [NSKeyedArchiver archivedDataWithRootObject:session.discoveryToken requiringSecureCoding:YES error:NULL] : nil;
    if (!mine.length) { [session invalidate]; return; }
    [self token:mine of:ask];
    NIDiscoveryToken *peer = [NSKeyedUnarchiver unarchivedObjectOfClass:NIDiscoveryToken.class fromData:theirs error:NULL];
    if (!peer) { [session invalidate]; return; }
    [session runWithConfiguration:[[NINearbyPeerConfiguration alloc] initWithPeerToken:peer]];
    after(NearTime, ^{ [session invalidate]; });
}
- (void)session:(NISession *)session didRemoveNearbyObjects:(NSArray<NINearbyObject *> *)objects withReason:(NINearbyObjectRemovalReason)reason {
    (void)objects;
    // Lost for a moment: ranging starts again while the check lasts.
    if (reason == NINearbyObjectRemovalReasonTimeout && session.configuration) [session runWithConfiguration:session.configuration];
}
- (void)session:(NISession *)session didUpdateNearbyObjects:(NSArray<NINearbyObject *> *)objects {
    (void)session;
    float d = objects.firstObject ? objects.firstObject.distance : NINearbyObjectDistanceNotAvailable;
    if (d == NINearbyObjectDistanceNotAvailable || !(d >= 0)) return;
    int cm = d > 600 ? 60000 : (int)(d * 100);
    // Ten times a second else.
    if (_far >= 0 && cm - _far < 25 && _far - cm < 25) return;
    _far = cm;
    [self saw:1 cm:cm];
}
/// Held up by iOS (Face ID's panel may still be leaving): it does not go on by itself. Only while the check lasts: after that the session is invalid.
- (void)sessionSuspensionEnded:(NISession *)session { if (session.configuration) [session runWithConfiguration:session.configuration]; }
- (void)session:(NISession *)session didInvalidateWithError:(NSError *)error {
    (void)session;
    if (error.code == NIErrorCodeUserDidNotAllow) { _refused = YES; [self saw:2 cm:0]; }
}
#endif
@end

void vb_watch_begin(BloodView *view) { [VBWatch.one begin:view]; }
void vb_watch_end(void) { [VBWatch.one end]; }

// ---------------------------------------------------------------- from Blood
// Inside an event of the view: the bytes are Blood's until it returns, and nothing else is done before it has.

void vulti_ios_watch_took(void) { [VBWatch.one taken]; }
static void later(const uint8_t *bytes, size_t n, void (^then)(NSData *)) {
    NSData *all = [NSData dataWithBytes:bytes length:n];
    dispatch_async(dispatch_get_main_queue(), ^{ then(all); });
}
void vulti_ios_watch_say(const uint8_t *bytes, size_t n) { later(bytes, n, ^(NSData *m) { [VBWatch.one say:m]; }); }
void vulti_ios_watch_advertise(const uint8_t *token, size_t n) { if (n == 16) later(token, n, ^(NSData *t) { [VBWatch.one advertise:t]; }); }
void vulti_ios_watch_range(uint32_t ask, const uint8_t *theirs, size_t n) { later(theirs, n, ^(NSData *t) { [VBWatch.one range:t of:ask]; }); }
void vulti_ios_watch_call(bool code, const uint8_t *number, size_t n) { later(number, n, ^(NSData *t) { [VBWatch.one call:code number:[[NSString alloc] initWithData:t encoding:NSUTF8StringEncoding]]; }); }
void vulti_ios_watch_call_over(bool answered) { dispatch_async(dispatch_get_main_queue(), ^{ [VBWatch.one callOver:answered]; }); }
/// Milliseconds and how far an unlock came, no more than that (watch_laps.blood). At `info` the system keeps it in memory and writes no file.
void vulti_ios_watch_times(const uint8_t *line, size_t n) { os_log_info(OS_LOG_DEFAULT, "%{public}.*s", (int)n, (const char *)line); }
/// Somebody pressed Connect: how it stands is said again, with the time in which the watch may still come.
void vulti_ios_watch_anew(void) { dispatch_async(dispatch_get_main_queue(), ^{ [VBWatch.one comes]; [VBWatch.one state]; }); }
void vulti_ios_watch_wait(uint64_t ms) { dispatch_async(dispatch_get_main_queue(), ^{ [VBWatch.one wait:ms]; }); }
void vulti_ios_bluetooth(void) { dispatch_async(dispatch_get_main_queue(), ^{ [VBWatch.one bluetooth]; }); }
