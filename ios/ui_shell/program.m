// The iPhone app's program: all of it is in Frameworks/VultiFill.framework (ios/ext/build.sh), which AutoFill and the share sheet have too, so the core is in the app once.
#import <UIKit/UIKit.h>
NSString *vulti_ios_begin(void);     // main.m

int main(int argc, char **argv) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, vulti_ios_begin()); }
}
