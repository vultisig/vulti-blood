// The iPhone app's frame: one scene, one BloodView, what covers it in the app switcher, and what wakes it. Everything a person sees is
// Blood's (entry.blood). EXPERIMENT, for test vaults alone.
#import "BloodView.h"
#import "BloodApp.h"
#include <stdlib.h>
void ui_metal_begin_early(void);     // pkg/ui/mac/ui_abi.h
#ifdef VB_DRIVE
void vb_drive(BloodView *view);     // drive.m: works the app by a script, in the simulator's builds alone
#endif

// entry.blood's numbers for BloodView.post.
enum { Dark = 1, Light = 2, Foreground = 5, PinchBegin = 6, PinchMove = 7, PinchEnd = 8 };

static NSString *const Name = @"Vulti Blood Screens";     // blood/ui_app/core/own_name.blood; build.sh refuses another

@interface Page : UIViewController <UIGestureRecognizerDelegate>
@property(nonatomic, readonly) BloodView *blood;
@end

@implementation Page {
    dispatch_source_t _bell;
}
- (void)loadView {
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    // A folder of the test's own, beside where the app's will be: its keys are software's, in a file.
    NSString *home = [NSString stringWithFormat:@"%@/Library/Application Support/%@/test", NSHomeDirectory(), Name];
    NSDictionary *info = NSBundle.mainBundle.infoDictionary;
    NSString *mode = @"";
#ifdef VB_DRIVE
    if (getenv("VB_SCRIPT")) mode = @"\nscript";
#endif
    NSString *begun = [NSString stringWithFormat:@"%@\n%@\n%@\n%@\n%@ (%@)%@", home, NSBundle.mainBundle.resourcePath,
                       NSLocale.preferredLanguages.firstObject ?: @"en", dark ? @"dark" : @"light",
                       info[@"CFBundleShortVersionString"] ?: @"?", info[@"CFBundleVersion"] ?: @"?", mode];
    BloodView *view = [[BloodView alloc] initWithState:[begun dataUsingEncoding:NSUTF8StringEncoding]];
    _blood = view;
    self.view = view;
    UIPinchGestureRecognizer *pinch = [[UIPinchGestureRecognizer alloc] initWithTarget:self action:@selector(pinch:)];
    pinch.delegate = self;
    [view addGestureRecognizer:pinch];
    view.failed = ^(NSString *why) { NSLog(@"Vulti Blood: %@", why); };
    __weak Page *page = self;
    view.opened = ^(uint64_t handle) { [page listen:vulti_ios_bell(handle)]; };
    [self registerForTraitChanges:@[ UITraitUserInterfaceStyle.class ] withHandler:^(id<UITraitEnvironment> now, UITraitCollection *was) {
        (void)was;
        [page.blood post:now.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark ? Dark : Light bytes:nil];
    }];
}

// Keep UIKit's normal scroll and edge gestures everywhere except over
// a visible gallery image. Blood performs the same hit check on begin.
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gesture {
    if (_blood.away || !_blood.handle) return NO;
    CGPoint p = [gesture locationInView:_blood];
    return vulti_ios_gallery_hit(_blood.handle, (float)p.x, (float)p.y);
}

- (void)pinch:(UIPinchGestureRecognizer *)gesture {
    if (_blood.away) return;
    if (gesture.state == UIGestureRecognizerStateBegan || gesture.state == UIGestureRecognizerStateChanged) {
        CGPoint p = [gesture locationInView:_blood];
        const float sample[] = {(float)gesture.scale, (float)p.x, (float)p.y};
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

- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskPortrait; }
@end

@interface Scene : UIResponder <UIWindowSceneDelegate>
@property(nonatomic, strong) UIWindow *window;
@end

@implementation Scene {
    UIWindow *_cover;
    UIBackgroundTaskIdentifier _task;
}
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    (void)session; (void)options;
    _task = UIBackgroundTaskInvalid;
    Page *page = [Page new];
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = page;
    [self.window makeKeyAndVisible];
#ifdef VB_DRIVE
    vb_drive((BloodView *)page.view);
#endif
}

// The picture that iOS keeps for the app switcher is taken after this: a plain window lies over everything, sheets too (AppCover,
// VultiPhoneApp.swift). And the vault locks, with a little of the background's time so that `bye` goes out (lockInBackground).
- (void)sceneDidEnterBackground:(UIScene *)scene {
    BOOL bare = NO;
#ifdef VB_DRIVE
    // The broken copy, for the check of what iOS keeps (run.sh, NO_COVER=1): without the cover the kept picture must show the app.
    bare = getenv("VB_NO_COVER") != NULL;
#endif
    if (!_cover && !bare) {
        UIWindow *w = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
        w.windowLevel = UIWindowLevelAlert + 1;
        w.rootViewController = [UIViewController new];
        w.rootViewController.view.backgroundColor = UIColor.systemBackgroundColor;
        w.hidden = NO;
        [w layoutIfNeeded];
        _cover = w;
    }
    [self endTask];
    __weak Scene *me = self;
    _task = [UIApplication.sharedApplication beginBackgroundTaskWithName:@"lock" expirationHandler:^{ [me endTask]; }];
    BloodView *view = ((Page *)self.window.rootViewController).blood;
    view.away = YES;
    vulti_ios_left(view.handle);
    [view wake];
    [self endWhenNotSharing];
}

// A pair, a share or a sync waits while the person is in another app (pasting a code there): the time iOS allows goes to it.
- (void)endWhenNotSharing {
    __weak Scene *me = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        Scene *s = me;
        if (!s || s->_task == UIBackgroundTaskInvalid) return;
        if (vulti_ios_busy(((Page *)s.window.rootViewController).blood.handle)) [s endWhenNotSharing]; else [s endTask];
    });
}

- (void)endTask {
    if (_task == UIBackgroundTaskInvalid) return;
    [UIApplication.sharedApplication endBackgroundTask:_task];
    _task = UIBackgroundTaskInvalid;
}

// The app's own picture first, the locked one, and then the cover goes: nothing of before is seen for a frame.
- (void)sceneWillEnterForeground:(UIScene *)scene {
    (void)scene;
    BloodView *view = ((Page *)self.window.rootViewController).blood;
    [view post:Foreground bytes:nil];
    view.away = NO;
    [view layoutIfNeeded];
    _cover.hidden = YES;
    _cover = nil;
}
@end

@interface App : UIResponder <UIApplicationDelegate>
@end
@implementation App
@end

int main(int argc, char **argv) {
    // The device, the shaders and the first pipelines are made on another thread while UIKit starts (reports/handoff/ios/opt-1.md).
    setenv("BLOOD_UI_METAL_EARLY", "1", 1);
    ui_metal_begin_early();
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass(App.class)); }
}
