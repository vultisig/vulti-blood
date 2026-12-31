#pragma once
#import <Foundation/Foundation.h>
typedef struct { float minimum, maximum, preferred; } CAFrameRateRange;
CAFrameRateRange CAFrameRateRangeMake(float a, float b, float c);
CFTimeInterval CACurrentMediaTime(void);
@interface CALayer : NSObject @property CGRect frame; @property(readonly) CALayer *superlayer; @property(weak) id delegate; @property(strong) CALayer *mask; @property CGFloat cornerRadius, contentsScale; @property(copy) NSString *contentsGravity; - (instancetype)presentationLayer; @end
extern NSString *const kCAGravityTopLeft, *const kCAGravityResize;
@interface CAMetalLayer : CALayer @end
@interface CADisplayLink : NSObject
+ (CADisplayLink *)displayLinkWithTarget:(id)t selector:(SEL)s;
@property(getter=isPaused, nonatomic) BOOL paused;
@property(nonatomic) CAFrameRateRange preferredFrameRateRange;
- (void)addToRunLoop:(NSRunLoop *)r forMode:(NSRunLoopMode)m;
- (void)invalidate;
@end
