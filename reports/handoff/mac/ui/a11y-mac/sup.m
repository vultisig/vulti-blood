#import <Cocoa/Cocoa.h>
@interface E : NSAccessibilityElement @end
@implementation E
- (BOOL)accessibilityPerformPress { return YES; }
@end
int main(void) { @autoreleasepool { [NSApplication sharedApplication];
  E *e = [E new]; e.accessibilityRole = NSAccessibilityButtonRole;
  printf("element responds to accessibilityActionNames: %d, view: %d, NSObject: %d\n", [e respondsToSelector:@selector(accessibilityActionNames)], [NSView instancesRespondToSelector:@selector(accessibilityActionNames)], [NSObject instancesRespondToSelector:@selector(accessibilityActionNames)]);
  printf("class of superclass impl: %p %p\n", [NSAccessibilityElement instanceMethodForSelector:@selector(accessibilityActionNames)], [NSObject instanceMethodForSelector:@selector(accessibilityActionNames)]);
  @try { NSArray *a = [e accessibilityActionNames]; printf("returned: %s\n", a.description.UTF8String); } @catch (NSException *x) { printf("exception: %s: %s\n", x.name.UTF8String, x.reason.UTF8String); }
  @try { NSString *d = [e accessibilityActionDescription:@"AXPress"]; printf("description: %s\n", d.UTF8String); } @catch (NSException *x) { printf("exception: %s: %s\n", x.name.UTF8String, x.reason.UTF8String); }
} }
