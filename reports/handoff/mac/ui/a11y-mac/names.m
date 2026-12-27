// names PID : the raw answer of AXUIElementCopyActionNames for elements of every window of one program, and of each attribute-name count
#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>
static int n;
static id get(AXUIElementRef e, CFStringRef a) { CFTypeRef v = NULL; AXUIElementCopyAttributeValue(e, a, &v); return CFBridgingRelease(v); }
static void walk(AXUIElementRef e, int d) {
    if (d > 9) return;
    CFArrayRef acts = NULL; AXError r = AXUIElementCopyActionNames(e, &acts);
    NSArray *a = CFBridgingRelease(acts);
    NSString *role = get(e, kAXRoleAttribute), *sub = get(e, kAXSubroleAttribute);
    id t = get(e, kAXTitleAttribute); if (![t isKindOfClass:NSString.class] || ![t length]) t = get(e, kAXDescriptionAttribute);
    printf("%*s%s/%s \"%s\": error %d, %s [%s]\n", d * 2, "", role.UTF8String, sub.UTF8String ?: "-", [t description].UTF8String ?: "", r, a ? [NSString stringWithFormat:@"%lu", a.count].UTF8String : "NULL", [a componentsJoinedByString:@" "].UTF8String ?: "");
    int i = 0; for (id k in (NSArray *)get(e, kAXChildrenAttribute)) { if ([role isEqual:@"AXList"] && i++ > 1) break; walk((__bridge AXUIElementRef)k, d + 1); }
}
int main(int c, char **v) { @autoreleasepool {
    if (!AXIsProcessTrusted()) { puts("not trusted"); return 2; }
    AXUIElementRef app = AXUIElementCreateApplication(atoi(v[1])); AXUIElementSetMessagingTimeout(app, 5);
    for (id w in (NSArray *)get(app, kAXWindowsAttribute)) walk((__bridge AXUIElementRef)w, 0);
} }
