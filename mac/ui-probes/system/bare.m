// The controls for memory.sh, with no Blood in them, each in a process of its own:
//   bare metal | metal-draw | appkit   [tick=MS] [for=S] [size=WxH]
// metal only clears its window; metal-draw also compiles a shader and draws with it; appkit shows the
// same text in twenty labels. Each redraws every `tick` ms for the first `for` seconds, then stands still.
#import <Cocoa/Cocoa.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>

static NSString *option(NSString *name, NSString *otherwise) {
    for (NSString *a in NSProcessInfo.processInfo.arguments)
        if ([a hasPrefix:[name stringByAppendingString:@"="]]) return [a substringFromIndex:name.length + 1];
    return otherwise;
}

static NSString *const kShader = @"#include <metal_stdlib>\nusing namespace metal;\n"
    "vertex float4 v(uint i [[vertex_id]]) { return float4(float(i & 1) * 4 - 1, float(i >> 1) * 4 - 1, 0, 1); }\n"
    "fragment float4 f() { return float4(0.1, 0.2, 0.3, 1); }\n";

int main(void) {
    @autoreleasepool {
        NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
        NSString *kind = args.count > 1 ? args[1] : @"metal";
        NSArray<NSString *> *wh = [option(@"size", @"700x560") componentsSeparatedByString:@"x"];
        const double tick = option(@"tick", @"1000").doubleValue / 1000.0, stop = option(@"for", @"7").doubleValue;
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        NSWindow *win = [[NSWindow alloc] initWithContentRect:NSMakeRect(200, 200, wh[0].doubleValue, wh[1].doubleValue)
                                                    styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
        win.releasedWhenClosed = NO;
        win.title = kind;
        void (^draw)(void) = nil;
        if ([kind isEqual:@"appkit"]) {
            NSMutableArray<NSView *> *rows = [NSMutableArray array];
            for (int i = 0; i < 20; i++) [rows addObject:[NSTextField labelWithString:[NSString stringWithFormat:@"Login %d", i]]];
            win.contentView = [NSStackView stackViewWithViews:rows];
            ((NSStackView *)win.contentView).orientation = NSUserInterfaceLayoutOrientationVertical;
            __block int n = 0;
            draw = ^{ ((NSTextField *)rows[0]).stringValue = [NSString stringWithFormat:@"ticks %d", ++n]; };
        } else {
            id<MTLDevice> dev = MTLCreateSystemDefaultDevice();
            id<MTLCommandQueue> queue = [dev newCommandQueue];
            CAMetalLayer *layer = [CAMetalLayer layer];
            layer.device = dev;
            layer.pixelFormat = MTLPixelFormatBGRA8Unorm_sRGB;
            layer.contentsScale = win.backingScaleFactor;
            layer.drawableSize = CGSizeMake(wh[0].doubleValue * win.backingScaleFactor, wh[1].doubleValue * win.backingScaleFactor);
            win.contentView.layer = layer;
            win.contentView.wantsLayer = YES;
            id<MTLRenderPipelineState> pso = nil;
            if ([kind isEqual:@"metal-draw"]) {
                NSError *err = nil;
                id<MTLLibrary> lib = [dev newLibraryWithSource:kShader options:nil error:&err];
                MTLRenderPipelineDescriptor *pd = [[MTLRenderPipelineDescriptor alloc] init];
                pd.vertexFunction = [lib newFunctionWithName:@"v"];
                pd.fragmentFunction = [lib newFunctionWithName:@"f"];
                pd.colorAttachments[0].pixelFormat = layer.pixelFormat;
                pso = lib ? [dev newRenderPipelineStateWithDescriptor:pd error:&err] : nil;
                if (!pso) { fprintf(stderr, "bare: %s\n", err.localizedDescription.UTF8String); return 1; }
            }
            draw = ^{
                @autoreleasepool {
                    id<CAMetalDrawable> d = [layer nextDrawable];
                    if (!d) return;
                    MTLRenderPassDescriptor *p = [MTLRenderPassDescriptor renderPassDescriptor];
                    p.colorAttachments[0].texture = d.texture;
                    p.colorAttachments[0].loadAction = MTLLoadActionClear;
                    p.colorAttachments[0].storeAction = MTLStoreActionStore;
                    id<MTLCommandBuffer> cb = [queue commandBuffer];
                    id<MTLRenderCommandEncoder> e = [cb renderCommandEncoderWithDescriptor:p];
                    if (pso) {
                        [e setRenderPipelineState:pso];
                        [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
                    }
                    [e endEncoding];
                    [cb presentDrawable:d];
                    [cb commit];
                }
            };
        }
        [win makeKeyAndOrderFront:nil];
        [NSApp activate];
        draw();
        const double t0 = CACurrentMediaTime();
        if (tick > 0) [NSTimer scheduledTimerWithTimeInterval:tick repeats:YES block:^(NSTimer *t) {
            if (CACurrentMediaTime() - t0 > stop) [t invalidate]; else draw();
        }];
        [NSApp run];
    }
    return 0;
}
