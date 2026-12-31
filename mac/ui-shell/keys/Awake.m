// The Mac's program: the display stays on while two devices are paired by a code. Nothing calls it by a symbol (blood/ui_shell/app.blood
// asks for the class by its name), so each program names its object: app.sh for both of its own, mac/ext/one/build.sh.
#import <Foundation/Foundation.h>

@interface VBAwake : NSObject
@end
@implementation VBAwake
+ (void)vbPairingDisplay:(BOOL)on {
    static id lease;
    NSProcessInfo *process = NSProcessInfo.processInfo;
    if (on && !lease) {
        lease = [process beginActivityWithOptions:(NSActivityIdleDisplaySleepDisabled | NSActivityIdleSystemSleepDisabled) reason:@"Pairing Vulti devices"];
    } else if (!on && lease) {
        [process endActivity:lease];
        lease = nil;
    }
}
@end
