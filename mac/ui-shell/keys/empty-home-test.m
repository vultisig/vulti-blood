// clang -fobjc-arc -framework Foundation -framework Security empty-home-test.m -o /tmp/empty-home-test
#import "TestGroup.h"

int main(void) {
    @autoreleasepool {
        NSFileManager *fm = NSFileManager.defaultManager;
        NSString *tmp = [NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
        NSString *home = [tmp stringByAppendingPathComponent:@"private"];
        NSString *group = [tmp stringByAppendingPathComponent:@"shared"];
        NSString *slots = [home stringByAppendingPathComponent:@"homes/0/slots"];
        NSString *vault = [group stringByAppendingPathComponent:@"homes/0/vault.bin"];
        NSData *marker = [@"{\"v\":1,\"colour\":\"gold\"}" dataUsingEncoding:NSUTF8StringEncoding];
        for (NSString *root in @[home, group]) {
            NSString *zero = [root stringByAppendingPathComponent:@"homes/0"];
            assert([fm createDirectoryAtPath:zero withIntermediateDirectories:YES attributes:nil error:nil]);
            assert([marker writeToFile:[zero stringByAppendingPathComponent:@"home.json"] atomically:YES]);
        }
        VBPrepareEmptyHome(home, group);
        assert(![fm fileExistsAtPath:slots]);
        for (NSString *root in @[home, group])
            assert([NSData.data writeToFile:[root stringByAppendingPathComponent:@"homes/moved"] atomically:YES]);
        assert([marker writeToFile:vault atomically:YES]);
        VBPrepareEmptyHome(home, group);
        assert(![fm fileExistsAtPath:slots]);
        assert([[NSData dataWithContentsOfFile:vault] isEqual:marker]);
        assert([fm removeItemAtPath:vault error:nil]);
        assert([fm createSymbolicLinkAtPath:slots withDestinationPath:group error:nil]);
        VBPrepareEmptyHome(home, group);
        assert([[fm destinationOfSymbolicLinkAtPath:slots error:nil] isEqual:group]);
        assert([fm removeItemAtPath:slots error:nil]);
        VBPrepareEmptyHome(home, group);
        BOOL dir = NO;
        assert([fm fileExistsAtPath:slots isDirectory:&dir] && dir);
        assert(![fm fileExistsAtPath:vault]);
        NSString *existing = [slots stringByAppendingPathComponent:@"example"];
        assert([marker writeToFile:existing atomically:YES]);
        VBPrepareEmptyHome(home, group);
        assert([[NSData dataWithContentsOfFile:existing] isEqual:marker]);
        assert([fm removeItemAtPath:tmp error:nil]);
    }
    return 0;
}
