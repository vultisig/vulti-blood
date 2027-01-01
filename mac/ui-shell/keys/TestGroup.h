// Upgrade only the two pre-production identities. Never overwrite a vault
// or rotate an existing quick key. Original stores remain for rollback.
#import <Foundation/Foundation.h>
#import <Security/Security.h>
static BOOL VBTransferQuick(NSString *service, NSString *shared, NSString *keyGroup) {
    NSDictionary *base = @{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrAccount:@"quickkey.enclave",
        (__bridge id)kSecAttrService:service, (__bridge id)kSecReturnData:@YES,
        (__bridge id)kSecUseDataProtectionKeychain:@YES};
    CFTypeRef raw = NULL;
    OSStatus rc = SecItemCopyMatching((__bridge CFDictionaryRef)base, &raw);
#if TARGET_OS_OSX
    if (rc == errSecItemNotFound) {
        NSMutableDictionary *legacy = base.mutableCopy;
        [legacy removeObjectForKey:(__bridge id)kSecUseDataProtectionKeychain];
        rc = SecItemCopyMatching((__bridge CFDictionaryRef)legacy, &raw);
    }
#endif
    NSData *source = CFBridgingRelease(raw);
    if (rc == errSecItemNotFound) return NO;
    if (rc || !source.length) return NO;
    NSMutableDictionary *q = base.mutableCopy;
    q[(__bridge id)kSecAttrService] = shared;
    q[(__bridge id)kSecAttrAccessGroup] = keyGroup;
    NSMutableDictionary *add = q.mutableCopy;
    [add removeObjectForKey:(__bridge id)kSecReturnData];
    add[(__bridge id)kSecValueData] = source;
    add[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly;
    rc = SecItemAdd((__bridge CFDictionaryRef)add,NULL);
    if (rc && rc != errSecDuplicateItem) return NO;
    CFTypeRef back = NULL;
    rc = SecItemCopyMatching((__bridge CFDictionaryRef)q,&back);
    NSData *check = CFBridgingRelease(back);
    return !rc && [source isEqualToData:check];
}
// Legacy 26.9 creates both colour markers before the first vault. Only
// finish that pristine layout. A missing slot directory next to existing
// vault data must still be rejected by the storage layer.
static void VBPrepareEmptyHome(NSString *home, NSString *group) {
    NSFileManager *fm = NSFileManager.defaultManager;
    for (NSString *root in @[home, group]) {
        NSArray *names = [fm contentsOfDirectoryAtPath:root error:nil];
        if (!names) return;
        for (NSString *name in @[@"vault.bin", @"slots", @"no-vault", @"blobs", @"quick.bin", @"front", @"main"])
            if ([names containsObject:name]) return;
        NSString *homes = [root stringByAppendingPathComponent:@"homes"];
        if (![[fm attributesOfItemAtPath:homes error:nil].fileType isEqual:NSFileTypeDirectory]) return;
        NSArray *dirs = [fm contentsOfDirectoryAtPath:homes error:nil];
        if (dirs.count != 2 || ![dirs containsObject:@"0"] || ![dirs containsObject:@"moved"]) return;
        if (![[fm attributesOfItemAtPath:[homes stringByAppendingPathComponent:@"moved"] error:nil].fileType isEqual:NSFileTypeRegular]) return;
        NSString *zero = [homes stringByAppendingPathComponent:@"0"];
        if (![[fm attributesOfItemAtPath:zero error:nil].fileType isEqual:NSFileTypeDirectory]) return;
        if (![[fm contentsOfDirectoryAtPath:zero error:nil] isEqualToArray:@[@"home.json"]]) return;
        NSString *meta = [zero stringByAppendingPathComponent:@"home.json"];
        NSDictionary *attrs = [fm attributesOfItemAtPath:meta error:nil];
        if (![attrs.fileType isEqual:NSFileTypeRegular] || attrs.fileSize > 1024) return;
        NSData *data = [NSData dataWithContentsOfFile:meta];
        id obj = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        if (![obj isKindOfClass:NSDictionary.class] || ![obj[@"v"] isEqual:@1] ||
            ![obj[@"colour"] isKindOfClass:NSString.class]) return;
    }
    [fm createDirectoryAtPath:[home stringByAppendingPathComponent:@"homes/0/slots"]
       withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil];
}
#if !TARGET_OS_OSX
// Any other app than the installed Blood one (release/names.py: the rehearsal of the update from the released app, or a build in that app's place): the group
// that its Info.plist names. Nothing is copied: what is there is the released app's, or nothing, and app.places says which.
static NSString *VBNamedGroup(NSString *home) {
    id group = NSBundle.mainBundle.infoDictionary[@"VultiAppGroup"];
    if (![group isKindOfClass:NSString.class] || ![group length]) return nil;
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *dest = [fm containerURLForSecurityApplicationGroupIdentifier:group].path;
    if (!dest.length || ![fm createDirectoryAtPath:dest withIntermediateDirectories:YES attributes:nil error:nil]) return nil;
    VBPrepareEmptyHome(home, dest);
    return dest;
}
#endif
static NSString *VBUpgradeGroup(NSString *home) {
#if TARGET_OS_OSX
    NSString *identifier = @"org.vulti.blood.lab", *service = identifier;
    NSString *main = home;
#else
    NSString *identifier = @"org.vulti.blood", *service = @"org.vulti.blood";
    NSString *main = [home stringByAppendingPathComponent:@"main"];
#endif
#if TARGET_OS_OSX
    if (![NSBundle.mainBundle.bundleIdentifier isEqual:identifier]) return nil;
#else
    if (![NSBundle.mainBundle.bundleIdentifier isEqual:identifier]) return VBNamedGroup(home);
#endif
    NSString *shared = [identifier stringByAppendingString:@".shared"];
    NSString *keyGroup = [@"243DQ8379V." stringByAppendingString:shared];
    NSString *group = TARGET_OS_OSX ? keyGroup : [@"group." stringByAppendingString:shared];
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *dest = [fm containerURLForSecurityApplicationGroupIdentifier:group].path;
    if (!dest.length || ![fm createDirectoryAtPath:dest withIntermediateDirectories:YES attributes:nil error:nil]) return nil;
    // The flat Lab copy must never touch numbered homes, even after a partial move.
    // The shared disk layer checks both roots and binds the selected home at open.
    BOOL numbered = NO;
    for (NSString *root in @[home, dest]) {
        NSError *err = nil;
        NSDictionary *attrs = [fm attributesOfItemAtPath:[root stringByAppendingPathComponent:@"homes"] error:&err];
        if (!attrs && (![err.domain isEqual:NSCocoaErrorDomain] || err.code != NSFileReadNoSuchFileError)) return nil;
        if (attrs && ![attrs.fileType isEqual:NSFileTypeDirectory]) return nil;
        if (attrs) numbered = YES;
    }
    if (numbered) {
        for (NSString *root in @[home, dest])
            if (![fm fileExistsAtPath:[root stringByAppendingPathComponent:@"homes"]]) return nil;
        VBPrepareEmptyHome(home, dest);
        return dest;
    }
    if ([fm fileExistsAtPath:[dest stringByAppendingPathComponent:@"front"]]) return nil;
    NSString *marker = [dest stringByAppendingPathComponent:@".blood-upgrade-v1"];
    if ([fm fileExistsAtPath:marker]) return dest;
    NSArray *names = [@"activity-peers.json activity.bin codes-in.json codes-out.json device-name device.bin device.json done.json help-done.json inbox inbox.log lost-kept.json main.log member news-uses.json news.json peers.json relay.json remind-asked remind-off roster.count roster.json uses.bin vault.bin" componentsSeparatedByString:@" "];
    NSArray *quick = @[@"quick.bin",@"quick-memo.bin",@"quick-decoy.bin",@"ssh-root.bin"];
    NSMutableDictionary *files = [NSMutableDictionary dictionary];
    for (NSString *name in [names arrayByAddingObjectsFromArray:quick]) {
        NSString *src = [([quick containsObject:name] ? home : main) stringByAppendingPathComponent:name];
        NSString *dst = [dest stringByAppendingPathComponent:name];
        NSError *error = nil;
        NSDictionary *attrs = [fm attributesOfItemAtPath:src error:&error];
        if (!attrs && (error.code != NSFileReadNoSuchFileError || [fm fileExistsAtPath:dst])) return nil;
        if (!attrs) continue;
        if (![attrs.fileType isEqual:NSFileTypeRegular] && ![attrs.fileType isEqual:NSFileTypeDirectory]) return nil;
        if ([fm fileExistsAtPath:dst] && ![fm contentsEqualAtPath:src andPath:dst]) return nil;
        files[dst] = src;
    }
    if (files.count && !VBTransferQuick(service,shared,keyGroup)) return nil;
    for (NSString *dst in files) {
        if (![fm fileExistsAtPath:dst] && ![fm copyItemAtPath:files[dst] toPath:dst error:nil]) return nil;
        if (![fm contentsEqualAtPath:files[dst] andPath:dst]) return nil;
    }
    return [[NSData data] writeToFile:marker options:NSDataWritingWithoutOverwriting error:nil] ? dest : nil;
}
