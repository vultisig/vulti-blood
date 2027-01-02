// The iPhone app's frame: one scene, one BloodView, what covers it in the app switcher, and what wakes it. Everything a person sees is
// Blood's (entry.blood). EXPERIMENT, for test vaults alone.
#import "BloodView.h"
#import "WatchSeam.h"
#import "BloodApp.h"
#import <QuartzCore/QuartzCore.h>
#include <stdlib.h>
void ui_metal_begin_early(void);     // pkg/ui/mac/ui_abi.h
#ifdef VB_DRIVE
void vb_drive(BloodView *view);     // drive.m: works the app by a script, in the simulator's builds alone
#endif

// entry.blood's numbers for BloodView.post; the watch's, from 20, are WatchSeam.m's.
enum { Dark = 1, Light = 2, Foreground = 5, CameraLeft = 6, CameraRight = 7, SetupLink = 8, PinchBegin = 9, PinchMove = 10, PinchEnd = 11, Transparency = 12, FindList = 13, PhotoLeft = 14, PhotoRight = 15, Look = 25, Away = 26, Covers = 27 };

// Since when the app is out of sight, by the clock that runs while the phone sleeps and that no date changes; 0: it is not. And whether iOS said meanwhile that the phone was
// being locked: some ten seconds after it was, and never on a phone without a passcode.
static uint64_t leftAt;
static BOOL phoneLocked, timeIsUp;
// Blood asks these before it takes anything at all while the app is out of sight (`asks_first`, entry.blood), whoever woke it: how long it has been, in milliseconds; and 1, the
// phone is or was locked, 2, iOS stops the app after this turn.
uint64_t vulti_ios_gone(void) { return leftAt ? (clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) - leftAt) / NSEC_PER_MSEC : 0; }
uint32_t vulti_ios_phone(void) { return (phoneLocked || !UIApplication.sharedApplication.protectedDataAvailable ? 1 : 0) | (timeIsUp ? 2 : 0); }
static NSData *howLong(void) {
    struct __attribute__((packed)) { uint64_t gone; uint8_t phone; } said = { vulti_ios_gone(), (uint8_t)vulti_ios_phone() };
    return [NSData dataWithBytes:&said length:sizeof said];
}

// The preview is above Metal. Place the two scanner controls above it too,
// and keep their actions in Blood so every scan flow uses the same cleanup.
#import <objc/runtime.h>
@interface CALayer (VultiLiveScan)
- (void)vbScannerMode:(NSInteger)mode;
@end
@implementation CALayer (VultiLiveScan)
- (void)vbScannerMode:(NSInteger)mode {
    UIView *controls = objc_getAssociatedObject(self, @selector(vbScannerMode:));
    if (!mode) {
        [controls removeFromSuperview];
        objc_setAssociatedObject(self, @selector(vbScannerMode:), nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (![self.superlayer.delegate isKindOfClass:BloodView.class]) return;
    BloodView *view = (BloodView *)self.superlayer.delegate;
    self.mask = nil;
    self.cornerRadius = 0;
    self.frame = view.bounds;
    if (controls && controls.tag == mode) { controls.frame = view.bounds; return; }
    [controls removeFromSuperview];
    controls = [[UIView alloc] initWithFrame:view.bounds];
    controls.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    controls.tag = mode;
    controls.accessibilityViewIsModal = YES;
    [view addSubview:controls];
    objc_setAssociatedObject(self, @selector(vbScannerMode:), controls, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak BloodView *weakView = view;
    for (NSInteger i=0; i<(mode==2 ? 1 : 2); ++i) {
        UIButtonConfiguration *style = UIButtonConfiguration.filledButtonConfiguration;
        style.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
        style.baseBackgroundColor = [UIColor colorWithWhite:0 alpha:0.62];
        style.baseForegroundColor = UIColor.whiteColor;
        style.image = [UIImage systemImageNamed:i ? @"photo" : (mode==3 ? @"checkmark" : @"xmark")];
        NSString *label = i ? NSLocalizedString(@"Choose image",nil) : (mode==3 ? NSLocalizedString(@"Done",nil) : NSLocalizedString(@"Cancel",nil));
        UIButton *button = [UIButton buttonWithConfiguration:style primaryAction:[UIAction actionWithHandler:^(__kindof UIAction *a) {
            (void)a;
            [weakView post:i ? CameraRight : CameraLeft bytes:nil];
        }]];
        button.accessibilityLabel = label;
        button.translatesAutoresizingMaskIntoConstraints = NO;
        [controls addSubview:button];
        UILayoutGuide *safe = controls.safeAreaLayoutGuide;
        [NSLayoutConstraint activateConstraints:@[
            [button.widthAnchor constraintEqualToConstant:48],
            [button.heightAnchor constraintEqualToConstant:48],
            i ? [button.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-18] : [button.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:18],
            i ? [button.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-16] : [button.topAnchor constraintEqualToAnchor:safe.topAnchor constant:12]
        ]];
    }
}
@end

// Every sheet of the system's that the app puts up goes through here (photos_ios.blood). UIKit says that one is there in the completion, and nothing before: on iOS 27 a first
// sheet took two seconds and more, without a parent and with nothing presented. One that UIKit refuses is never heard of again: it counts as on its way for a minute.
static NSMutableArray<UIViewController *> *coming;
static const char Asked, Came, Back, Ended;
// Quick Look was closed: nothing else would wake the app, and the decrypted copy would lie there until somebody touches the screen.
@interface LookEnded : NSObject
@property(nonatomic, weak) BloodView *view;
@end
@implementation LookEnded
- (void)previewControllerDidDismiss:(id)sheet { (void)sheet; [self.view wake]; }
@end
@interface UIViewController (LookEnded)
- (void)setDelegate:(id)to;
@end
static uint64_t upMs(void) { return clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / NSEC_PER_MSEC; }
void vulti_ios_show(void *on, void *what) {
    UIViewController *page = (__bridge UIViewController *)on, *sheet = (__bridge UIViewController *)what;
    if (!coming) coming = [NSMutableArray new];
    [coming addObject:sheet];
    objc_setAssociatedObject(sheet, &Asked, @(upMs()), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    Class look = NSClassFromString(@"QLPreviewController");
    if (look && [sheet isKindOfClass:look] && [page.view isKindOfClass:BloodView.class]) {
        LookEnded *ended = [LookEnded new];
        ended.view = (BloodView *)page.view;
        objc_setAssociatedObject(sheet, &Ended, ended, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [sheet setDelegate:ended];
    }
    [page presentViewController:sheet animated:YES completion:^{
        [coming removeObjectIdenticalTo:sheet];
        objc_setAssociatedObject(sheet, &Came, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        // Taken back while it was on its way: a lock, or the app's end of it.
        if (objc_getAssociatedObject(sheet, &Back)) [sheet.presentingViewController dismissViewControllerAnimated:NO completion:nil];
    }];
}
bool vulti_ios_came(void *what) { return objc_getAssociatedObject((__bridge UIViewController *)what, &Came) != nil; }
// Whether a sheet can come up over the page now: it is in a window, nothing of ours is on its way (`presentedViewController` does not know that yet), and what is over it, an
// alert too, is going. Nothing else was ever refused (simulator, iOS 27.2).
bool vulti_ios_free(void *on) {
    UIViewController *page = (__bridge UIViewController *)on;
    for (UIViewController *sheet in [coming copy]) {
        NSNumber *asked = objc_getAssociatedObject(sheet, &Asked);
        if (upMs() - asked.unsignedLongLongValue > 60000) [coming removeObjectIdenticalTo:sheet];
    }
    return !coming.count && page.view.window && (!page.presentedViewController || page.presentedViewController.isBeingDismissed);
}
// Nothing of it is to be seen from now on. One that is still coming up has no parent, and is taken away all the same; should UIKit bring it up after that, it goes in
// the completion, and it is hidden.
void vulti_ios_put_away(void *what) {
    UIViewController *sheet = (__bridge UIViewController *)what, *under = sheet.presentingViewController;
    if (vulti_ios_came(what) && !under) return;
    objc_setAssociatedObject(sheet, &Back, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    sheet.view.hidden = YES;
    [(under ?: sheet) dismissViewControllerAnimated:NO completion:^{ [coming removeObjectIdenticalTo:sheet]; }];
}

#if !TARGET_OS_SIMULATOR
#import "../../mac/ui-shell/keys/TestGroup.h"
static NSString *VBReadyFolder(NSString *home) {
    NSString *dest = VBUpgradeGroup(home);
    if (!dest.length) return nil;
    NSData *a = [home dataUsingEncoding:NSUTF8StringEncoding], *g = [dest dataUsingEncoding:NSUTF8StringEncoding];
    return vulti_ios_storage_ready(a.bytes, a.length, g.bytes, g.length) ? dest : nil;
}
#endif

@interface Page : UIViewController <UIGestureRecognizerDelegate>
@property(nonatomic, readonly) BloodView *blood;
@end

@implementation Page {
    dispatch_source_t _bell;
    NSTimer *_look;
    NSMutableData *_setup;
}
- (void)deliverSetup {
    if (!_blood.handle || !_setup || _blood.away) return;
    NSMutableData *data = _setup;
    _setup = nil;
    [_blood post:SetupLink bytes:data];
    [data resetBytesInRange:NSMakeRange(0, data.length)];
}
- (void)takeSetup:(Page *)other { _setup = other->_setup; other->_setup = nil; }
- (void)receiveSetup:(NSSet<UIOpenURLContext *> *)contexts {
    for (UIOpenURLContext *ctx in contexts)
        if ([ctx.URL.scheme.lowercaseString isEqualToString:@"otpauth"] && [self receiveLink:ctx.URL]) break;
}
// A code of Vulti's that the Camera app read, at the address that the app may open (ios/lab/names.py). iOS gives it as an activity and not as a URL.
- (void)receiveActivities:(NSSet<NSUserActivity *> *)activities {
    for (NSUserActivity *a in activities) {
        NSURL *url = a.webpageURL;
        if (![a.activityType isEqualToString:NSUserActivityTypeBrowsingWeb] || ![url.scheme.lowercaseString isEqualToString:@"https"]) continue;
        if ([url.host.lowercaseString isEqualToString:@"vulti.org"] && [url.path isEqualToString:@"/c"] && [self receiveLink:url]) break;
    }
}
// Blood reads it, and waits with it for what it needs. The later of two that come before the app is in front is the one that counts.
- (BOOL)receiveLink:(NSURL *)url {
    NSString *link = url.absoluteString;
    NSUInteger count = [link lengthOfBytesUsingEncoding:NSUTF8StringEncoding];
    if (!count || count > 8192) return NO;
    [_setup resetBytesInRange:NSMakeRange(0, _setup.length)];
    _setup = [NSMutableData dataWithLength:count];
    [link getBytes:_setup.mutableBytes maxLength:count usedLength:NULL encoding:NSUTF8StringEncoding options:0 range:NSMakeRange(0,link.length) remainingRange:NULL];
    [self deliverSetup];
    return YES;
}
// Blood draws every page. What is here before it: the folder that the app shares with its extensions, which only iOS can give. Without it there is no
// vault to open, or to make: iOS says so in its own way, and each return to the app looks again (sceneDidBecomeActive).
- (void)loadView {
#if TARGET_OS_SIMULATOR
    NSString *home = [NSHomeDirectory() stringByAppendingString:@"/Library/Application Support/Vulti Blood Screens/test"];
#else
    // The folder's name is release/names.py's, by way of Info.plist. Under another the device's slots would not be found; without one nothing is opened.
    NSString *name = NSBundle.mainBundle.infoDictionary[@"VultiFolder"];
    NSString *home = [NSString stringWithFormat:@"%@/Library/Application Support/%@", NSHomeDirectory(), name];
#endif
    NSString *mode = @"";
#if !TARGET_OS_SIMULATOR
    NSString *dest = name.length ? VBReadyFolder(home) : nil;
    if (!dest) {
        self.view = [UIView new];
        UIContentUnavailableConfiguration *no = UIContentUnavailableConfiguration.emptyConfiguration;
        // One page for every reason, and the app knows of no vault here: it says what holds for each of them, and claims nothing about what is on the disk.
        no.text = @"Vault unavailable";
        no.secondaryText = @"Unlock and try again. If this stays, open your vault on another device, or restore its backup on a new one.";
        self.contentUnavailableConfiguration = no;
        self.view.backgroundColor = UIColor.systemBackgroundColor;
        return;
    }
    mode = [@"\n" stringByAppendingString:dest];
#endif
#ifdef VB_DRIVE
    if (getenv("VB_SCRIPT")) mode = @"\nscript";
#endif
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    NSDictionary *info = NSBundle.mainBundle.infoDictionary;
    NSString *begun = [NSString stringWithFormat:@"%@\n%@\n%@\n%@\n%@%@", home, NSBundle.mainBundle.resourcePath,
                       NSLocale.preferredLanguages.firstObject ?: @"en", dark ? @"dark" : @"light",
                       info[@"CFBundleShortVersionString"] ?: @"?", mode];
    BloodView *view = [[BloodView alloc] initWithState:[begun dataUsingEncoding:NSUTF8StringEncoding]];
    _blood = view;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(transparencyChanged:)
        name:UIAccessibilityReduceTransparencyStatusDidChangeNotification object:nil];
    self.view = view;
    UIPinchGestureRecognizer *pinch = [[UIPinchGestureRecognizer alloc] initWithTarget:self action:@selector(pinch:)];
    pinch.delegate = self;
    [view addGestureRecognizer:pinch];
    // The kind alone (decision 63): `why` may be a trap's text, which has values in it.
    view.failed = ^(NSString *why) { (void)why; NSLog(@"Vulti Blood: the view failed, trap %d", (int)blood_last_trap_code()); vb_watch_end(); };
    __weak Page *page = self;
    view.opened = ^(uint64_t handle) { [page listen:vulti_ios_bell(handle)]; dispatch_async(dispatch_get_main_queue(), ^{ [page deliverSetup]; if (page.blood) vb_watch_begin(page.blood); }); };
    [self registerForTraitChanges:@[ UITraitUserInterfaceStyle.class ] withHandler:^(id<UITraitEnvironment> now, UITraitCollection *was) {
        (void)was;
        [page.blood post:now.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark ? Dark : Light bytes:nil];
    }];
}

// Keep the responder chain's existing commands. UIKit can validate one
// before the scene resigns active or a text field takes focus.
- (NSArray<UIKeyCommand *> *)keyCommands {
    NSArray<UIKeyCommand *> *other = [super keyCommands];
    if (_blood.isFirstResponder || self.presentedViewController) return other;
    UIKeyCommand *find = [UIKeyCommand keyCommandWithInput:@"f" modifierFlags:UIKeyModifierCommand action:@selector(findInList:)];
    return other ? [other arrayByAddingObject:find] : @[find];
}
- (BOOL)canUseShortcut {
#ifdef VB_DRIVE
    if (getenv("VB_SCRIPT")) return NO;
#endif
    UIWindow *window = _blood.window;
    return window.isKeyWindow && !window.hidden && window.windowScene &&
        window.windowScene.activationState == UISceneActivationStateForegroundActive &&
        !self.view.hidden && !_blood.hidden && !_blood.away && !_blood.isFirstResponder && !self.presentedViewController &&
        _blood.handle;
}
- (BOOL)canFindInList {
    return [self canUseShortcut] && vulti_ios_can_find(_blood.handle);
}
- (BOOL)canPerformAction:(SEL)action withSender:(id)sender {
    if (action == @selector(findInList:)) return [self canFindInList];
    return [super canPerformAction:action withSender:sender];
}
- (void)findInList:(UIKeyCommand *)sender {
    (void)sender;
    if ([self canFindInList]) [_blood post:FindList bytes:nil];
}

- (void)pressesBegan:(NSSet<UIPress *> *)presses withEvent:(UIPressesEvent *)event {
    UIKey *key = presses.count == 1 ? presses.anyObject.key : nil;
    BOOL right = key.keyCode == UIKeyboardHIDUsageKeyboardRightArrow;
    if ((right || key.keyCode == UIKeyboardHIDUsageKeyboardLeftArrow) && !key.modifierFlags &&
        [self canUseShortcut] && vulti_ios_can_step_photo(_blood.handle, right)) {
        [_blood post:right ? PhotoRight : PhotoLeft bytes:nil];
        return;
    }
    [super pressesBegan:presses withEvent:event];
}

// Defer delivery until after any in-flight frame. A covered view
// already rebuilds on return. Blood reads the current setting at draw time.
- (void)transparencyChanged:(NSNotification *)note {
    (void)note;
    __weak Page *page = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        BloodView *view = page.blood;
        if (view.handle && !view.away) [view post:Transparency bytes:nil];
    });
}

// Keep UIKit's normal scroll and edge gestures everywhere except over
// a visible gallery image. Blood performs the same hit check on begin.
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gesture {
    if (_blood.away || !_blood.handle) return NO;
    CGPoint p = [gesture locationInView:_blood];
    CGFloat by = _blood.pointScale;
    return vulti_ios_gallery_hit(_blood.handle, (float)(p.x / by), (float)(p.y / by));
}

- (void)pinch:(UIPinchGestureRecognizer *)gesture {
    if (_blood.away) return;
    if (gesture.state == UIGestureRecognizerStateBegan || gesture.state == UIGestureRecognizerStateChanged) {
        CGPoint p = [gesture locationInView:_blood];
        CGFloat by = _blood.pointScale;
        const float sample[] = {(float)gesture.scale, (float)(p.x / by), (float)(p.y / by)};
        [_blood post:gesture.state == UIGestureRecognizerStateBegan ? PinchBegin : PinchMove
               bytes:[NSData dataWithBytes:sample length:sizeof sample]];
    } else {
        [_blood post:PinchEnd bytes:nil];
    }
}

// A job that is done, or another thread, writes a byte: the next frame looks. Blood reads it (Bell.quiet).
- (void)listen:(int)fd {
    if (fd < 0) return;
    __weak Page *page = self;
    _bell = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, (uintptr_t)fd, 0, dispatch_get_main_queue());
    dispatch_source_set_event_handler(_bell, ^{ [page.blood wake]; });
    dispatch_resume(_bell);
}

// At rest no frame comes: twice a minute one looks whether the vault has been left alone (`check_idle`, the released app's timer of AppModel.checkIdle).
- (void)viewDidLoad {
    [super viewDidLoad];
    __weak Page *page = self;
    _look = [NSTimer scheduledTimerWithTimeInterval:30 repeats:YES block:^(NSTimer *timer) {
        BloodView *view = page.blood;
        if (!page) [timer invalidate]; else if (view.handle && !view.away) [view wake];
    }];
    _look.tolerance = 5;
}

- (BOOL)prefersHomeIndicatorAutoHidden { return YES; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskPortrait; }
@end

@interface Scene : UIResponder <UIWindowSceneDelegate>
@property(nonatomic, strong) UIWindow *window;
- (void)connect:(UIWindowScene *)scene;
- (void)cover;
@end

// The ground of the gold row of tones.blood.
enum { GROUND_DARK = 0x120D08, GROUND_LIGHT = 0xFFF8F4 };
static UIColor *rgb(uint32_t c) { return [UIColor colorWithRed:(c >> 16 & 255) / 255.0 green:(c >> 8 & 255) / 255.0 blue:(c & 255) / 255.0 alpha:1]; }

// Which Scene has the window of a UIScene.
static const char Owner;
@implementation Scene {
    UIWindow *_cover;
    NSUInteger _turns;      // how often the app became active, or was no longer
    UIBackgroundTaskIdentifier _task;
}
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    (void)session;
    [self connect:(UIWindowScene *)scene];
    [(Page *)self.window.rootViewController receiveSetup:options.URLContexts];
    [(Page *)self.window.rootViewController receiveActivities:options.userActivities];
}
// Once for each scene, whoever says first that it is there: UIKit here above, or `adopt`.
- (void)connect:(UIWindowScene *)scene {
    if (self.window) return;
    _task = UIBackgroundTaskInvalid;
    // UIKit may give the scene its delegate after `adopt` did: then the window that is there goes over to it, with its page, and no second one is made.
    Scene *before = objc_getAssociatedObject(scene, &Owner);
    objc_setAssociatedObject(scene, &Owner, self, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    BOOL made = before.window != nil;
    if (made) {
        self.window = before.window;
        before.window = nil;
        _cover = before->_cover;
        before->_cover = nil;
    } else {
        self.window = [[UIWindow alloc] initWithWindowScene:scene];
        self.window.rootViewController = [Page new];
        [self.window makeKeyAndVisible];
    }
    __weak Scene *me = self;
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationProtectedDataWillBecomeUnavailable object:nil queue:nil usingBlock:^(NSNotification *n) {
        (void)n;
        BloodView *view = ((Page *)me.window.rootViewController).blood;
        phoneLocked = YES;
        // In front too: the phone is locked over an app before that is told that it was left.
        if (view.handle) [view post:Away bytes:howLong()];
    }];
#ifdef VB_DRIVE
    if (!made && getenv("VB_SCRIPT")) vb_drive(((Page *)self.window.rootViewController).blood);
#endif
}

// A plain window lies over everything, sheets too (AppCover, VultiPhoneApp.swift), from the moment in which the app is no longer active until it is active again. In every build:
// release/capture is about the pictures that a person takes, never about those that iOS keeps. Going up only as the app goes to the background was too late: as the phone's lock
// screen slid away, iOS showed the page of before for a moment (simulator, 3 of 3). Under it a form, its keyboard and a sheet on its way stay as they are.
- (void)cover {
    BOOL bare = NO;
#ifdef VB_DRIVE
    // The broken copy, for the check of what iOS keeps (run.sh, NO_COVER=1): without the cover the kept picture must show the app.
    bare = getenv("VB_NO_COVER") != NULL;
#endif
    if (_cover || bare) return;
    UIWindow *w = [[UIWindow alloc] initWithWindowScene:self.window.windowScene];
    w.windowLevel = UIWindowLevelAlert + 1;
    w.rootViewController = [UIViewController new];
    // The app's own ground, light and dark: iOS takes its picture in both.
    w.rootViewController.view.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *t) { return rgb(t.userInterfaceStyle == UIUserInterfaceStyleDark ? GROUND_DARK : GROUND_LIGHT); }];
    w.hidden = NO;
    [w layoutIfNeeded];
    _cover = w;
    [CATransaction flush];
}
- (void)uncover {
    if (!_cover) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _cover.hidden = YES;
    _cover = nil;
    [CATransaction commit];
    [CATransaction flush];
}
// A notice, Control Centre, a check of the face or a sheet of the system's comes through here too: what is uncovered of a secret is covered, and nothing else ends.
- (void)sceneWillResignActive:(UIScene *)scene {
    (void)scene;
    _turns++;
    BloodView *view = ((Page *)self.window.rootViewController).blood;
    if (!view.handle || !vulti_ios_shows(view.handle)) return;
    [self cover];
    [view post:Covers bytes:nil];
}

// An open vault stays open (decision 104): all of the background's time is taken, to hear that the phone is being locked. Then, and with what is under way without a vault, a
// little of it goes to the lock, so that `bye` goes out (lockInBackground).
- (void)sceneDidEnterBackground:(UIScene *)scene {
    (void)scene;
    _turns++;
    [self cover];
    if (!((Page *)self.window.rootViewController).blood) return;
    leftAt = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW);
    phoneLocked = NO;
    [self endTask];
    __weak Scene *me = self;
    _task = [UIApplication.sharedApplication beginBackgroundTaskWithName:@"lock" expirationHandler:^{ timeIsUp = YES; [((Page *)me.window.rootViewController).blood wake]; timeIsUp = NO; [me endTask]; }];
    BloodView *view = ((Page *)self.window.rootViewController).blood;
    view.away = YES;
    vulti_ios_left(view.handle);
    [view wake];
    [self endWhenNotSharing];
}

// A pair, a share or a sync waits while the person is in another app (pasting a code there): the time iOS allows goes to it. So does what was just saved,
// with the vault locked. No display link runs meanwhile: the app is woken here once a second, for its own times.
- (void)endWhenNotSharing {
    __weak Scene *me = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        Scene *s = me;
        if (!s || s->_task == UIBackgroundTaskInvalid) return;
        BloodView *view = ((Page *)s.window.rootViewController).blood;
        [view wake];
        if (vulti_ios_busy(view.handle)) [s endWhenNotSharing]; else [s endTask];
    });
}

- (void)endTask {
    if (_task == UIBackgroundTaskInvalid) return;
    [UIApplication.sharedApplication endBackgroundTask:_task];
    _task = UIBackgroundTaskInvalid;
}

- (void)scene:(UIScene *)scene openURLContexts:(NSSet<UIOpenURLContext *> *)contexts {
    [(Page *)self.window.rootViewController receiveSetup:contexts];
}
- (void)scene:(UIScene *)scene continueUserActivity:(NSUserActivity *)activity {
    [(Page *)self.window.rootViewController receiveActivities:[NSSet setWithObject:activity]];
}
- (void)sceneDidBecomeActive:(UIScene *)scene {
    Page *page = (Page *)self.window.rootViewController;
    // The shared folder was not there: the same from the beginning, with the link that waits.
    if (!page.blood) { Page *again = [Page new]; [again takeSetup:page]; self.window.rootViewController = page = again; }
    // The phone was locked over the app, and iOS never said that the app was out of sight: it is in front again all the same.
    if (phoneLocked && !leftAt && page.blood.handle) {
        NSData *said = howLong();
        phoneLocked = NO;
        [page.blood post:Foreground bytes:said];
        page.blood.away = YES;      // the view draws at once as it comes back from that
        page.blood.away = NO;
        [page.blood layoutIfNeeded];
    }
    // By now it is settled whether the vault is open, and drawn. But as the phone is locked iOS says for 12 ms that the app is active again, and keeps what is on the screen then:
    // the cover goes a tenth of a second later, and only if nothing was said since.
    NSUInteger turn = ++_turns;
    __weak Scene *me = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 100 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        Scene *s = me;
        if (s && s->_turns == turn && scene.activationState == UISceneActivationStateForegroundActive) [s uncover];
    });
    [page deliverSetup];
}
- (void)sceneWillEnterForeground:(UIScene *)scene {
    (void)scene;
    BloodView *view = ((Page *)self.window.rootViewController).blood;
    // The app starts with this call too, and has not been away then.
    NSData *said = howLong();
    leftAt = 0;
    phoneLocked = NO;
    [view post:Foreground bytes:said];
    // The frame with what there is now, the lock screen or the page: the cover stays over it until the app is active (`sceneDidBecomeActive`).
    view.away = NO;
    [view layoutIfNeeded];
}
@end

#ifdef VB_LOOKS
// A look for news while the app is out of sight (VB_LOOKS=1, to measure what it takes of the battery: reports/net/phone-away.md). iOS says when. The vault is
// locked, and the app looks only if it is still in memory. Each time leaves a line in Caches/looks.txt: when, the battery, and what came of it in numbers; no
// device, address or name.
#import <BackgroundTasks/BackgroundTasks.h>
static NSString *lookName(void) { return [NSBundle.mainBundle.bundleIdentifier stringByAppendingString:@".look"]; }
static void lookLine(NSString *what) {
    UIDevice.currentDevice.batteryMonitoringEnabled = YES;
    NSString *line = [NSString stringWithFormat:@"%.0f\t%d%%\t%ld\t%@\n", NSDate.date.timeIntervalSince1970, (int)lroundf(UIDevice.currentDevice.batteryLevel * 100), (long)UIDevice.currentDevice.batteryState, what];
    NSString *path = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"looks.txt"];
    NSFileHandle *f = [NSFileHandle fileHandleForWritingAtPath:path];
    if (!f) { [line writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil]; return; }
    [f seekToEndReturningOffset:nil error:nil];
    [f writeData:[line dataUsingEncoding:NSUTF8StringEncoding] error:nil];
    [f closeAndReturnError:nil];
}
static void lookNext(void) {
    BGAppRefreshTaskRequest *r = [[BGAppRefreshTaskRequest alloc] initWithIdentifier:lookName()];
    r.earliestBeginDate = [NSDate dateWithTimeIntervalSinceNow:15 * 60];
    NSError *no = nil;
    if (![BGTaskScheduler.sharedScheduler submitTaskRequest:r error:&no]) lookLine([NSString stringWithFormat:@"refused %ld", (long)no.code]);
}
static BloodView *lookView(void) {
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes)
        if ([s.delegate isKindOfClass:Scene.class]) return ((Page *)((Scene *)s.delegate).window.rootViewController).blood;
    return nil;
}
// `open` has the task until it was told that it is over: once, by whoever comes first, the look's end or iOS's own.
static void lookOver(NSMutableArray<BGTask *> *open, NSString *what, BOOL whole) {
    BGTask *task = open.firstObject;
    if (!task) return;
    [open removeAllObjects];
    lookLine(what);
    [task setTaskCompletedWithSuccess:whole];
}
static void lookOn(NSMutableArray<BGTask *> *open) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        if (!open.count) return;
        BloodView *view = lookView();
        [view wake];
        int32_t said = view.handle ? vulti_ios_looked(view.handle) : 0;
        if (said == -1) { lookOn(open); return; }
        lookOver(open, [NSString stringWithFormat:@"looked %d s, %d there, %@", said >> 16, (said >> 8) & 255, said & 1 ? @"news" : @"nothing"], YES);
    });
}
static void lookNow(BGTask *task) {
    lookNext();
    NSMutableArray<BGTask *> *open = [NSMutableArray arrayWithObject:task];
    BloodView *view = lookView();
    [view wake];
    NSString *not = !view.handle ? @"not in memory" : !view.away ? @"in front" : !UIApplication.sharedApplication.protectedDataAvailable ? @"phone locked" : nil;
    if (!not) { [view post:Look bytes:nil]; if (vulti_ios_looked(view.handle) != -1) not = @"no use"; }
    if (not) { lookOver(open, not, YES); return; }
    task.expirationHandler = ^{ dispatch_async(dispatch_get_main_queue(), ^{ lookOver(open, @"cut off", NO); }); };
    lookOn(open);
}
#endif

// iOS keeps an app's window session, and with it the name of the delegate that the app had when it was made. Another app of the same id was here before this one:
// its session comes back with its own delegate or with none, Info.plist is not asked, and nobody would make a window. So the scene gets ours, from here on for all
// that UIKit tells it. The session itself stays as it was kept: the app before this one finds its own again. What is not had this way: a link that started the
// app, for the notification does not bring it (one that comes while the app runs does: openURLContexts).
static void adopt(UIScene *scene) {
    if (![scene isKindOfClass:UIWindowScene.class] || ![scene.session.role isEqualToString:UIWindowSceneSessionRoleApplication]) return;
    if ([scene.delegate isKindOfClass:Scene.class]) return;
    // One view of the vault, whatever was kept: a second scene stays empty.
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes)
        if (s != scene && [s.delegate isKindOfClass:Scene.class] && ((Scene *)s.delegate).window) return;
    for (UIWindow *other in ((UIWindowScene *)scene).windows) if (![other.rootViewController isKindOfClass:Page.class]) { other.hidden = YES; other.windowScene = nil; }
    Scene *ours = objc_getAssociatedObject(scene, &Owner) ?: [Scene new];
    scene.delegate = ours;
    // Who covers and locks is the scene's delegate: without that nothing is drawn.
    if (scene.delegate != ours) return;
    [ours connect:(UIWindowScene *)scene];
    // Taken over when it is out of sight already: covered from the first picture on, until it is active.
    if (scene.activationState == UISceneActivationStateForegroundInactive || scene.activationState == UISceneActivationStateBackground) [ours cover];
}

@interface App : UIResponder <UIApplicationDelegate>
@end
@implementation App
// Before any scene is there.
- (BOOL)application:(UIApplication *)application willFinishLaunchingWithOptions:(NSDictionary *)options {
    (void)application; (void)options;
    [NSNotificationCenter.defaultCenter addObserverForName:UISceneWillConnectNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
        UIScene *scene = n.object;
        adopt(scene);
        // Once more when UIKit is through with the connecting: a delegate that it set after this one is found then.
        dispatch_async(dispatch_get_main_queue(), ^{ adopt(scene); });
    }];
    return YES;
}
#ifdef VB_LOOKS
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    (void)application; (void)options;
    [BGTaskScheduler.sharedScheduler registerForTaskWithIdentifier:lookName() usingQueue:dispatch_get_main_queue() launchHandler:^(BGTask *task) { lookNow(task); }];
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) { (void)n; lookLine(@"left"); lookNext(); }];
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationWillEnterForegroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) { (void)n; lookLine(@"back"); }];
    return YES;
}
#endif
@end

int main(int argc, char **argv) {
    // The device, the shaders and the first pipelines are made on another thread while UIKit starts (reports/handoff/ios/opt-1.md).
    setenv("BLOOD_UI_METAL_EARLY", "1", 1);
    ui_metal_begin_early();
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass(App.class)); }
}
