// Vulti in the share sheet (apple/ShareAction/ShareViewController.swift): the address that is shared goes to Blood (sheet.blood), Panel.m shows the rest.
#import "Panel.h"

@interface VultiShare : UIViewController
@end
@implementation VultiShare
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;
    for (NSExtensionItem *item in self.extensionContext.inputItems) {
        for (NSItemProvider *p in item.attachments) {
            if (![p hasItemConformingToTypeIdentifier:@"public.url"]) continue;
            [p loadItemForTypeIdentifier:@"public.url" options:nil completionHandler:^(id<NSSecureCoding> got, NSError *bad) {
                NSString *address = bad == nil && [(id)got isKindOfClass:NSURL.class] ? ((NSURL *)got).absoluteString : nil;
                dispatch_async(dispatch_get_main_queue(), ^{ [self share:address]; });
            }];
            return;
        }
    }
    [self share:nil];
}
- (void)share:(NSString *)address {
    NSData *a = VultiUTF8(address), *f = VultiFolder(), *l = VultiLanguage(), *w = VultiWords(l);
    uint64_t h = vulti_sheet_share(VultiBytes(a), a.length, VultiBytes(f), f.length, VultiBytes(l), l.length, VultiBytes(w), w.length);
    __weak VultiShare *me = self;
    VultiShow([[VultiPanel alloc] initWithCalls:&VultiSheetCalls handle:h ended:^(uint64_t sheet, BOOL whole) { (void)sheet; (void)whole; [me.extensionContext completeRequestReturningItems:@[] completionHandler:nil]; }], self);
}
@end
