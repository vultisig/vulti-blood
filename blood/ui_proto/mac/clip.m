// Copying a secret: marked concealed for clipboard managers, kept off other
// devices, and taken back after `seconds` unless something else was copied.
#import "up.h"

NSString *const UP_PRIVATE = @"vulti-proto";

int32_t up_copy(uint32_t general, const uint8_t *p, size_t n, uint32_t seconds) {
    NSPasteboard *b = general ? NSPasteboard.generalPasteboard : [NSPasteboard pasteboardWithName:UP_PRIVATE];
    [b prepareForNewContentsWithOptions:NSPasteboardContentsCurrentHostOnly];
    NSPasteboardItem *i = [NSPasteboardItem new];
    BOOL ok = [i setString:up_text(p, n) forType:NSPasteboardTypeString];
    for (NSString *t in @[ @"org.nspasteboard.ConcealedType", @"org.nspasteboard.TransientType" ]) [i setData:NSData.data forType:t];
    ok = ok && [b writeObjects:@[ i ]];
    NSInteger mine = b.changeCount;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, seconds * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        if (b.changeCount == mine) [b clearContents];
    });
    return ok;
}
