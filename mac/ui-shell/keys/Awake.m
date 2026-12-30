// The Mac's program: the display stays on while two devices are paired by a code. It is linked with no_driver.c, as what ships.
#import <Foundation/Foundation.h>
#import "no_driver.c"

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
