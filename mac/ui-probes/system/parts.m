// What Blood's own graphics memory is made of. A bare Metal window, without Blood, takes on what Blood's renderer has, one thing at a
// time, and says what each costs. Shaders and blending are Blood's own; what is drawn is one full-window rectangle a pipeline.
//   parts <shaders.metallib> ladder [first=copy|pipelines]     one after another, then still, then at ever slower rates
//   parts <shaders.metallib> upload                             a glyph atlas filled by a copy pass, a render pass, and the CPU
//   parts <shaders.metallib> floor                              what of a drawing window's memory can be had for less
//   parts <shaders.metallib> letgo=nothing|pipelines|queue     all at once, then still after dropping that much
#import <Cocoa/Cocoa.h>
#include "gputrace.h"

enum { PIPES = 9, SIDE = 2048 };
static NSString *const kNames[PIPES][2] = {
    { @"quad_vs", @"quad_fs" }, { @"tri_vs", @"tri_fs" }, { @"glyph_vs", @"glyph_fs" }, { @"glyph_vs", @"color_glyph_fs" }, { @"glyph_vs", @"icon_fs" },
    { @"stroke_vs", @"stroke_fs" }, { @"image_vs", @"image_fs" }, { @"vs_fullscreen", @"fs_blur" }, { @"vs_frosted", @"fs_frosted" } };

static id<MTLDevice> g_dev;
static id<MTLCommandQueue> g_queue;
static id<MTLLibrary> g_lib;
static CAMetalLayer *g_layer;
static id<MTLRenderPipelineState> g_pipe[PIPES];
static bool g_use[PIPES], g_copy, g_second, g_fill, g_write;
static bool g_no_pass, g_drop; // no render pass at all; the queue let go of after each frame, made again for the next
static int g_queue_max; // command buffers a new queue has room for; 0 as Metal has it
static id<MTLTexture> g_atlas, g_private, g_shared, g_aside; // g_aside: drawn into in place of the window, which then shows nothing
static id<MTLBuffer> g_inst, g_uni, g_stage;
static double g_took_ms = -1;
// Of the last frame, in ms: on the CPU, waiting for a drawable, encoding (with the CPU's own upload), committing; the kernel's part
// of the command buffer; and what the GPU took. Written by Metal's thread once the frame is through.
static struct { double drawable, encode, commit, kernel, gpu; } g_part;
static bool g_averages, g_parts, g_new; // print them; a frame went through since the last print
static dispatch_source_t g_timer, g_once;

static NSString *option(NSString *name, NSString *otherwise) {
    for (NSString *a in NSProcessInfo.processInfo.arguments)
        if ([a hasPrefix:[name stringByAppendingString:@"="]]) return [a substringFromIndex:name.length + 1];
    return otherwise;
}
// As build_pipeline in metal_mac.m.
static void make_pipe(int i) {
    MTLRenderPipelineDescriptor *pd = [[MTLRenderPipelineDescriptor alloc] init];
    pd.vertexFunction = [g_lib newFunctionWithName:kNames[i][0]];
    pd.fragmentFunction = [g_lib newFunctionWithName:kNames[i][1]];
    MTLRenderPipelineColorAttachmentDescriptor *c = pd.colorAttachments[0];
    c.pixelFormat = MTLPixelFormatBGRA8Unorm_sRGB;
    if (i != 7) {
        MTLBlendFactor dst = i == 0 ? MTLBlendFactorOneMinusSource1Alpha : MTLBlendFactorOneMinusSourceAlpha;
        c.blendingEnabled = YES;
        c.sourceRGBBlendFactor = MTLBlendFactorOne;
        c.sourceAlphaBlendFactor = i == 8 ? MTLBlendFactorSource1Alpha : MTLBlendFactorOne;
        c.destinationRGBBlendFactor = dst;
        c.destinationAlphaBlendFactor = dst;
    }
    NSError *err = nil;
    g_pipe[i] = [g_dev newRenderPipelineStateWithDescriptor:pd error:&err];
    if (!g_pipe[i]) printf("parts: %s: %s\n", kNames[i][1].UTF8String, err.localizedDescription.UTF8String);
}
static void make_atlas(void) {
    MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR8Unorm width:SIDE height:SIDE mipmapped:NO];
    td.usage = MTLTextureUsageShaderRead | MTLTextureUsageRenderTarget;
    td.storageMode = MTLStorageModePrivate;
    g_atlas = [g_dev newTextureWithDescriptor:td];
}
static void make_shared(void) {
    MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR8Unorm width:SIDE height:SIDE mipmapped:NO];
    td.usage = MTLTextureUsageShaderRead;
    td.storageMode = g_dev.hasUnifiedMemory ? MTLStorageModeShared : MTLStorageModeManaged;
    g_private = g_atlas;
    g_shared = [g_dev newTextureWithDescriptor:td];
}
static void draw_with(id<MTLRenderCommandEncoder> e, int i) {
    if (!g_use[i] || !g_pipe[i]) return;
    [e setRenderPipelineState:g_pipe[i]];
    // Every index a shader of Blood's reads has a buffer of 64 KB behind it.
    for (NSUInteger k = 0; k < 5; k++) {
        [e setVertexBuffer:k == 0 ? g_inst : g_uni offset:0 atIndex:k];
        [e setFragmentBuffer:k == 0 || k == 2 ? g_inst : g_uni offset:0 atIndex:k];
    }
    [e setFragmentTexture:g_atlas atIndex:0];
    [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6 instanceCount:1];
}
static void make_queue(void) { g_queue = g_queue_max ? [g_dev newCommandQueueWithMaxCommandBufferCount:(NSUInteger)g_queue_max] : [g_dev newCommandQueue]; }
// The page as the CPU would draw it, `w` by `h` pixels, handed to Core Animation.
static void draw_on_cpu(CALayer *into, size_t w, size_t h) {
    static int n;
    CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = CGBitmapContextCreate(NULL, w, h, 8, w * 4, rgb, (uint32_t)kCGImageAlphaPremultipliedFirst | (uint32_t)kCGBitmapByteOrder32Little);
    CGContextSetRGBFillColor(c, (n++ & 15) / 16.0, 0.4, 0.4, 1);
    CGContextFillRect(c, CGRectMake(0, 0, w, h));
    CGImageRef i = CGBitmapContextCreateImage(c);
    into.contents = (__bridge id)i;
    CGImageRelease(i); CGContextRelease(c); CGColorSpaceRelease(rgb);
}
static void draw(void) {
    @autoreleasepool {
        if (g_drop && !g_queue) make_queue();
        double t = CACurrentMediaTime();
        id<CAMetalDrawable> d = g_aside ? nil : [g_layer nextDrawable];
        double t1 = CACurrentMediaTime();
        if ((!d && !g_aside) || !g_queue) return;
        id<MTLTexture> picture = d ? d.texture : g_aside;
        if (g_write) {
            static uint8_t glyph[64 * 64];
            memset(glyph, (int)(t1 * 10) & 255, sizeof(glyph)); // new ones each time
            [g_shared replaceRegion:MTLRegionMake2D(0, 0, 64, 64) mipmapLevel:0 withBytes:glyph bytesPerRow:64];
        }
        id<MTLCommandBuffer> cb = [g_queue commandBuffer];
        if (g_copy) { // into the atlas; with no render pass, into the window's own picture
            id<MTLBlitCommandEncoder> b = [cb blitCommandEncoder];
            [b copyFromBuffer:g_stage sourceOffset:0 sourceBytesPerRow:64 sourceBytesPerImage:64 * 64 sourceSize:MTLSizeMake(64, 64, 1)
                    toTexture:g_no_pass ? picture : g_atlas destinationSlice:0 destinationLevel:0 destinationOrigin:MTLOriginMake(0, 0, 0)];
            [b endEncoding];
        }
        if (g_fill) { // what an upload by drawing would need: the atlas as it is, drawn into, kept
            MTLRenderPassDescriptor *p = [MTLRenderPassDescriptor renderPassDescriptor];
            p.colorAttachments[0].texture = g_atlas;
            p.colorAttachments[0].loadAction = MTLLoadActionLoad;
            p.colorAttachments[0].storeAction = MTLStoreActionStore;
            [[cb renderCommandEncoderWithDescriptor:p] endEncoding];
        }
        for (int pass = 0; pass < (g_no_pass ? 0 : g_second ? 2 : 1); pass++) {
            MTLRenderPassDescriptor *p = [MTLRenderPassDescriptor renderPassDescriptor];
            p.colorAttachments[0].texture = picture;
            p.colorAttachments[0].loadAction = pass == 0 ? MTLLoadActionClear : MTLLoadActionLoad;
            p.colorAttachments[0].storeAction = MTLStoreActionStore;
            id<MTLRenderCommandEncoder> e = [cb renderCommandEncoderWithDescriptor:p];
            for (int i = 0; i < PIPES; i++) draw_with(e, i);
            [e endEncoding];
        }
        if (d) [cb presentDrawable:d];
        double t2 = CACurrentMediaTime();
        __block double t3 = t2;
        [cb addCompletedHandler:^(id<MTLCommandBuffer> done) {
            g_part.drawable = (t1 - t) * 1000.0;
            g_part.encode = (t2 - t1) * 1000.0;
            g_part.commit = (t3 - t2) * 1000.0;
            g_part.kernel = (done.kernelEndTime - done.kernelStartTime) * 1000.0;
            g_part.gpu = (done.GPUEndTime - done.GPUStartTime) * 1000.0;
            if (done.error) printf("parts: %s\n", done.error.localizedDescription.UTF8String);
            g_took_ms = (CACurrentMediaTime() - t) * 1000.0;
            g_new = true;
            if (g_drop) dispatch_async(dispatch_get_main_queue(), ^{ g_queue = nil; });
        }];
        [cb commit];
        t3 = CACurrentMediaTime();
    }
}
static void every(double s) { // 0: stand still
    if (g_timer) dispatch_source_cancel(g_timer);
    g_timer = nil;
    if (s <= 0) return;
    g_timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(g_timer, DISPATCH_TIME_NOW, (uint64_t)(s * NSEC_PER_SEC), NSEC_PER_MSEC);
    dispatch_source_set_event_handler(g_timer, ^{ draw(); });
    dispatch_resume(g_timer);
}

// ---- steps ----

static NSMutableArray *g_steps;
static double g_before;
static void step(NSString *name, double seconds, void (^act)(void)) { [g_steps addObject:@[ name, @(seconds), [act copy] ]]; }
static void go(void) {
    if (g_steps.count == 0) exit(0);
    NSArray *s = g_steps.firstObject;
    [g_steps removeObjectAtIndex:0];
    g_before = gt_memory().graphics;
    gt_window();
    ((void (^)(void))s[2])();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)([s[1] doubleValue] * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        double g = gt_memory().graphics;
        pthread_mutex_lock(&g_gt_mu);
        printf("%-44s %+8.1f MB  now %6.1f  lowest %6.1f  highest %6.1f  last frame %.1f ms\n", [s[0] UTF8String], g - g_before, g, g_gt_low, g_gt_high, g_took_ms);
        if (g_averages) printf("      on average %.1f MB; the whole process %.1f MB\n", g_gt_sum / g_gt_n, gt_memory().footprint);
        if (g_parts && g_new) printf("      its CPU: drawable %.2f, encoding %.2f, commit %.2f; kernel %.2f; GPU %.2f ms\n", g_part.drawable, g_part.encode, g_part.commit, g_part.kernel, g_part.gpu);
        g_new = false;
        fflush(stdout);
        pthread_mutex_unlock(&g_gt_mu);
        go();
    });
}
static void step_copy(void) {
    step(@"glyph atlas, 2048 by 2048, made", 0.5, ^{ make_atlas(); });
    step(@"  a copy pass into it in each frame", 0.8, ^{ g_copy = true; });
}
static void step_pipes(void) {
    for (int i = 0; i < PIPES; i++) {
        step([NSString stringWithFormat:@"pipeline %@ made", kNames[i][1]], 0.5, ^{ make_pipe(i); });
        step(@"  and drawn with", 0.8, ^{ g_use[i] = true; });
    }
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 3) { fprintf(stderr, "parts <shaders.metallib> ladder | upload | floor | letgo=nothing|pipelines|queue\n"); return 2; }
        NSString *drop = option(@"letgo", @"");
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        NSWindow *win = [[NSWindow alloc] initWithContentRect:NSMakeRect(200, 200, 700, 560) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
        win.releasedWhenClosed = NO;
        g_dev = MTLCreateSystemDefaultDevice();
        g_queue = [g_dev newCommandQueue];
        g_layer = [CAMetalLayer layer];
        g_layer.device = g_dev;
        g_layer.pixelFormat = MTLPixelFormatBGRA8Unorm_sRGB;
        g_layer.contentsScale = win.backingScaleFactor;
        g_layer.drawableSize = CGSizeMake(700 * win.backingScaleFactor, 560 * win.backingScaleFactor);
        win.contentView.layer = g_layer;
        win.contentView.wantsLayer = YES;
        NSError *err = nil;
        g_lib = [g_dev newLibraryWithURL:[NSURL fileURLWithPath:@(argv[1])] error:&err];
        if (!g_lib) { fprintf(stderr, "parts: %s\n", err.localizedDescription.UTF8String); return 1; }
        g_inst = [g_dev newBufferWithLength:65536 options:MTLResourceStorageModeShared];
        g_uni = [g_dev newBufferWithLength:65536 options:MTLResourceStorageModeShared];
        g_stage = [g_dev newBufferWithLength:65536 options:MTLResourceStorageModeShared];
        float rect[4] = { 0, 0, 700, 560 }, uniforms[3] = { 700, 560, (float)win.backingScaleFactor };
        memcpy(g_inst.contents, rect, sizeof(rect));
        memcpy(g_uni.contents, uniforms, sizeof(uniforms));
        [win makeKeyAndOrderFront:nil];
        [NSApp activate];
        gt_start(true);
        g_steps = [NSMutableArray array];
        step(@"window, device, queue, library; nothing drawn", 1.0, ^{});
        if (drop.length > 0) {
            step(@"everything at once, 20 frames a second", 3.0, ^{
                make_atlas();
                for (int i = 0; i < PIPES; i++) { make_pipe(i); g_use[i] = true; }
                g_copy = g_second = true;
                every(0.05);
            });
            step([@"still for 0.5 s after dropping: " stringByAppendingString:drop], 0.5, ^{
                every(0);
                if (![drop isEqual:@"nothing"]) { for (int i = 0; i < PIPES; i++) g_pipe[i] = nil; g_lib = nil; }
                if ([drop isEqual:@"queue"]) g_queue = nil;
            });
            for (int k = 0; k < 8; k++) step(@"  half a second later", 0.5, ^{});
        } else if ([NSProcessInfo.processInfo.arguments containsObject:@"floor"]) {
            g_parts = g_averages = true;
            CGFloat k = win.backingScaleFactor;
            void (^rest)(void) = ^{ step(@"  still, the queue let go of", 2.0, ^{ every(0); g_queue = nil; }); };
            // Each kind: at work; at rest until the driver has let go, the queue kept; then one frame, whose kernel time is the wake.
            void (^kind)(NSString *, void (^)(void)) = ^(NSString *name, void (^set)(void)) {
                step(name, 2.0, ^{ set(); make_queue(); every(0.05); });
                for (int k = 0; k < 3; k++) {
                    step(@"  still", 2.5, ^{ every(0); });
                    step(@"  one frame after it", 0.4, ^{ draw(); });
                }
                rest();
            };
            rest();
            kind(@"an empty pass, 20 frames a second", ^{});
            for (NSNumber *n in @[ @2, @3, @4 ])
                kind([NSString stringWithFormat:@"the same, room for %@ command buffers", n], ^{ g_queue_max = (int)n.doubleValue; });
            kind(@"the same, the usual room again", ^{ g_queue_max = 0; });
            kind(@"a pass into a texture of the window's size, nothing shown", ^{
                MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm_sRGB width:(NSUInteger)(700 * k) height:(NSUInteger)(560 * k) mipmapped:NO];
                td.usage = MTLTextureUsageRenderTarget;
                td.storageMode = MTLStorageModePrivate;
                g_aside = [g_dev newTextureWithDescriptor:td];
            });
            kind(@"a picture of 64 by 64 pixels", ^{ g_aside = nil; g_layer.drawableSize = CGSizeMake(64, 64); });
            kind(@"no pass at all, only shown", ^{ g_layer.drawableSize = CGSizeMake(700 * k, 560 * k); g_no_pass = true; });
            kind(@"a copy into the window's picture, no render pass", ^{ g_layer.framebufferOnly = NO; g_copy = true; });
            step(@"an empty pass, one frame a second", 6.0, ^{ g_no_pass = g_copy = false; g_layer.framebufferOnly = YES; make_queue(); every(1.0); }); rest();
            step(@"the same, the queue let go of after each frame", 6.0, ^{ g_drop = true; every(1.0); }); rest();
            // Without Metal: Core Animation shows it, the window server draws.
            __block CALayer *over = nil;
            void (^cpu)(double, double, double) = ^(double w, double h, double s) {
                g_drop = false;
                if (!over) { over = [CALayer layer]; [g_layer addSublayer:over]; }
                over.frame = NSMakeRect(0, 0, w, h);
                every(s);
                dispatch_source_set_event_handler(g_timer, ^{ @autoreleasepool { draw_on_cpu(over, (size_t)(w * k), (size_t)(h * k)); } });
            };
            step(@"a code of 200 by 30 points drawn by the CPU, one a second", 6.0, ^{ cpu(200, 30, 1.0); }); rest();
            step(@"the whole window drawn by the CPU, 20 a second", 3.0, ^{ cpu(700, 560, 0.05); }); rest();
        } else if ([NSProcessInfo.processInfo.arguments containsObject:@"upload"]) {
            g_parts = true;
            printf("unified memory: %d\n", g_dev.hasUnifiedMemory);
            step(@"quads and glyphs drawn, 20 frames a second", 1.5, ^{ make_atlas(); make_shared(); make_pipe(0); make_pipe(2); g_use[0] = g_use[2] = true; every(0.05); });
            step(@"a render pass into the atlas in each frame", 1.5, ^{ g_fill = true; });
            step(@"written by the CPU into a shared atlas instead", 1.5, ^{ g_fill = false; g_atlas = g_shared; g_write = true; });
            step(@"a copy pass in its place", 1.5, ^{ g_write = false; g_atlas = g_private; g_copy = true; });
            step(@"no upload any more, drawing goes on", 0.5, ^{ g_copy = false; });
            for (int k = 0; k < 5; k++) step(@"  half a second later", 0.5, ^{});
            step(@"one copy pass a second", 3.0, ^{
                g_once = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
                dispatch_source_set_timer(g_once, DISPATCH_TIME_NOW, NSEC_PER_SEC, NSEC_PER_MSEC);
                dispatch_source_set_event_handler(g_once, ^{ g_copy = true; draw(); g_copy = false; });
                dispatch_resume(g_once);
            });
            step(@"still", 3.0, ^{ dispatch_source_cancel(g_once); every(0); });
            for (int k = 0; k < 3; k++) {
                step(@"one frame after a rest, no upload", 0.4, ^{ draw(); });
                step(@"  still", 3.0, ^{});
                step(@"one frame after a rest, a copy pass in it", 0.4, ^{ g_copy = true; draw(); g_copy = false; });
                step(@"  still", 3.0, ^{});
                step(@"one frame after a rest, a render pass into the atlas in it", 0.4, ^{ g_fill = true; draw(); g_fill = false; });
                step(@"  still", 3.0, ^{});
                step(@"one frame after a rest, written by the CPU", 0.4, ^{ g_atlas = g_shared; g_write = true; draw(); g_write = false; g_atlas = g_private; });
                step(@"  still", 3.0, ^{});
            }
        } else {
            step(@"an empty pass, 20 frames a second", 1.5, ^{ every(0.05); });
            if ([option(@"first", @"copy") isEqual:@"copy"]) { step_copy(); step_pipes(); }
            else { step(@"glyph atlas, 2048 by 2048, made", 0.5, ^{ make_atlas(); }); step_pipes(); step(@"  a copy pass into it in each frame", 0.8, ^{ g_copy = true; }); }
            step(@"a second pass over the same window", 0.8, ^{ g_second = true; });
            step(@"still", 0.5, ^{ every(0); });
            for (int k = 0; k < 8; k++) step(@"  half a second later", 0.5, ^{});
            step(@"one frame after that", 0.4, ^{ draw(); });
            step(@"still", 5.0, ^{});
            for (NSNumber *s in @[ @0.25, @0.5, @1.0, @2.0, @4.0 ])
                step([NSString stringWithFormat:@"one frame every %.2f s", s.doubleValue], fmax(4.0, s.doubleValue * 2.5), ^{ every(s.doubleValue); });
        }
        dispatch_async(dispatch_get_main_queue(), ^{ go(); });
        [NSApp run];
    }
    return 0;
}
