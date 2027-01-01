// Not Apple's header: what main.m uses of it.
#pragma once
#import <Foundation/Foundation.h>
@interface CATransaction : NSObject
+ (void)begin; + (void)commit; + (void)flush; + (void)setDisableActions:(BOOL)y;
@end
