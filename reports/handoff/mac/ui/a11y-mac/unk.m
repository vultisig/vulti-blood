// unk PID: an action the element does not offer, then is the program alive and answering?; and the text attributes with a parameter of the secure field
#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>
static id get(AXUIElementRef e, CFStringRef a) { CFTypeRef v = NULL; AXUIElementCopyAttributeValue(e, a, &v); return CFBridgingRelease(v); }
int main(int c, char **v) { @autoreleasepool {
  AXUIElementRef app = AXUIElementCreateApplication(atoi(v[1]));
  NSArray *ws = get(app, kAXWindowsAttribute); int attrs = 0, params = 0, hits = 0;
  for (id k in (NSArray *)get((__bridge AXUIElementRef)ws[0], kAXChildrenAttribute)) {
    AXUIElementRef e = (__bridge AXUIElementRef)k; NSString *role = get(e, kAXRoleAttribute);
    CFArrayRef n = NULL; AXUIElementCopyAttributeNames(e, &n); attrs += n ? CFArrayGetCount(n) : 0;
    CFArrayRef p = NULL; AXUIElementCopyParameterizedAttributeNames(e, &p);
    NSArray *pn = CFBridgingRelease(p); params += pn.count;
    if ([get(e, kAXSubroleAttribute) isEqual:@"AXSecureTextField"]) {
      printf("secure field, attributes with a parameter: %s\n", [pn componentsJoinedByString:@" "].UTF8String ?: "none");
      CFRange r = {0, 16}; AXValueRef rv = AXValueCreate(kAXValueTypeCFRange, &r);
      for (NSString *q in @[@"AXStringForRange", @"AXAttributedStringForRange"]) { CFTypeRef out = NULL; AXError er = AXUIElementCopyParameterizedAttributeValue(e, (__bridge CFStringRef)q, rv, &out); NSString *s = out ? [(__bridge id)out description] : @""; hits += [s containsString:@"never-to-be-read"]; printf("  %s of 0..16: error %d, %lu characters\n", q.UTF8String, er, s.length); }
    }
    if ([role isEqual:@"AXSlider"]) for (NSString *a in @[@"AXConfirm", @"AXPick"]) printf("slider asked for %s: error %d\n", a.UTF8String, AXUIElementPerformAction(e, (__bridge CFStringRef)a));
  }
  printf("attributes read over the window's children: %d, holding the test secret by range: %d\n", attrs, hits);
} }
