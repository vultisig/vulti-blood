// Smallest UIKit app around the toolkit's BloodViewController. Probe only.
// The iOS 27 SDK refuses to launch an app without the UIScene life cycle, so the window is made by a scene delegate.
#import <UIKit/UIKit.h>
#import "BloodViewController.h"

@interface AppScene : UIResponder <UIWindowSceneDelegate>
@property(nonatomic) UIWindow *window;
@end
@implementation AppScene
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    (void)session; (void)options;
    if (![scene isKindOfClass:UIWindowScene.class]) return;
    NSURL *dir = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    [NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:nil];
    // STAND-IN: the toolkit's host hands blood_ios_open the bytes of its snapshot file and nothing else. The app's entry reads from them
    // its folder, the person's language and the look, a line each; so they are written there before the view is made. A test folder
    // inside the app's own container; the keys in it are software keys.
    NSURL *folder = [dir URLByAppendingPathComponent:@"test-vault"];
    [NSFileManager.defaultManager createDirectoryAtURL:folder withIntermediateDirectories:YES attributes:nil error:nil];
    NSURL *begun = [dir URLByAppendingPathComponent:@"begun.txt"];
    BOOL dark = NSProcessInfo.processInfo.environment[@"VB_DARK"] != nil;
    NSString *told = [NSString stringWithFormat:@"%@\n%@\n%@", folder.path, NSLocale.preferredLanguages.firstObject ?: @"en", dark ? @"dark" : @"light"];
    [told writeToURL:begun atomically:YES encoding:NSUTF8StringEncoding error:nil];
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = [[BloodViewController alloc] initWithSnapshotURL:begun];
    [self.window makeKeyAndVisible];
    NSLog(@"vb: window up");
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@end
@implementation AppDelegate
- (UISceneConfiguration *)application:(UIApplication *)app configurationForConnectingSceneSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    (void)app; (void)options;
    UISceneConfiguration *c = [[UISceneConfiguration alloc] initWithName:@"Default" sessionRole:session.role];
    c.delegateClass = AppScene.class;
    return c;
}
@end
int main(int argc, char **argv) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass(AppDelegate.class)); }
}
