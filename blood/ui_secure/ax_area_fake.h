// What a11y_mac.m asks of AppKit for an editor of many lines and the stand-in of mac/ui-probes/a11y does not have yet.
#ifndef AX_AREA_FAKE
#define AX_AREA_FAKE
#import <Cocoa/Cocoa.h>
@interface NSAttributedString : NSObject { NSString *text; }
- (id)initWithString:(NSString *)s;
- (NSString *)string;
@end
@interface NSWindow (Area)
- (NSRect)convertRectFromScreen:(NSRect)r;
@end
@interface NSView (Area)
- (NSRect)convertRect:(NSRect)r fromView:(NSView *)v;
@end
#endif
#ifdef AX_AREA_BODIES
@implementation NSAttributedString
- (id)initWithString:(NSString *)s { if ((self = [super init])) text = [s copy]; return self; }
- (NSString *)string { return text; }
@end
@implementation NSWindow (Area)
- (NSRect)convertRectFromScreen:(NSRect)r { return r; }
@end
@implementation NSView (Area)
- (NSRect)convertRect:(NSRect)r fromView:(NSView *)v { (void)v; return r; }
@end
#endif
