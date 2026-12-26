// Which part of what Blood's renderer does makes Metal's driver take memory while something is drawn.
//   xcrun clang -fobjc-arc -O2 -Wall memory_parts.m -framework Cocoa -framework Metal -framework QuartzCore -o memory-parts
//   for c in plain blend dual array textures blit quad tri glyph stroke; do ./memory-parts $c <blood checkout>; done
// Each case is a bare Metal window with one thing added, 13 s, and prints the process's footprint at 5 s,
// when it draws 60 times a second, and at 12 s, five seconds after the last frame. `quad` to `stroke`
// are Blood's own shaders, each drawing one empty instance. Never compiled when it was written.
#import <Cocoa/Cocoa.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#include <mach/mach.h>

static double footprint_mb(void) {
    task_vm_info_data_t i;
    mach_msg_type_number_t n = TASK_VM_INFO_COUNT;
    if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&i, &n) != KERN_SUCCESS) return -1.0;
    return (double)i.phys_footprint / 1048576.0;
}

static NSString *const kShader = @"#include <metal_stdlib>\nusing namespace metal;\n"
    "vertex float4 v(uint i [[vertex_id]]) { return float4(float(i & 1) * 4 - 1, float(i >> 1) * 4 - 1, 0, 1); }\n"
    // Blood's vertex shaders pick a corner like this.
    "vertex float4 v_array(uint i [[vertex_id]], constant float4 &r [[buffer(0)]]) {\n"
    "  float2 c[6] = { r.xy, r.zy, r.xw, r.zy, r.zw, r.xw }; return float4(c[i % 6], 0, 1); }\n"
    "fragment float4 f() { return float4(0.1, 0.2, 0.3, 1); }\n"
    "struct Two { float4 a [[color(0), index(0)]]; float4 b [[color(0), index(1)]]; };\n"
    "fragment Two f_dual() { return { float4(0.1, 0.2, 0.3, 1), float4(1) }; }\n"
    "fragment float4 f_tex(float4 p [[position]], texture2d<float> a [[texture(0)]], texture2d<float> b [[texture(1)]]) {\n"
    "  constexpr sampler s(filter::linear); return a.sample(s, p.xy / 2048) + b.sample(s, p.xy / 1024); }\n";

int main(int argc, char **argv) {
    @autoreleasepool {
        NSString *kind = argc > 1 ? @(argv[1]) : @"plain";
        NSDictionary<NSString *, NSArray<NSString *> *> *own = @{
            @"plain": @[@"v", @"f"], @"blend": @[@"v", @"f"], @"dual": @[@"v", @"f_dual"], @"array": @[@"v_array", @"f"],
            @"textures": @[@"v", @"f_tex"], @"blit": @[@"v", @"f"] };
        NSDictionary<NSString *, NSArray<NSString *> *> *bloods = @{
            @"quad": @[@"quad_vs", @"quad_fs"], @"tri": @[@"tri_vs", @"tri_fs"], @"glyph": @[@"glyph_vs", @"glyph_fs"], @"stroke": @[@"stroke_vs", @"stroke_fs"] };
        NSArray<NSString *> *names = own[kind] ?: bloods[kind];
        if (!names || (bloods[kind] && argc < 3)) { fprintf(stderr, "no such case, or no blood checkout named\n"); return 2; }
        NSString *source = kShader;
        if (bloods[kind]) {
            NSString *dir = [@(argv[2]) stringByAppendingPathComponent:@"pkg/ui/mac"];
            NSString *types = [NSString stringWithContentsOfFile:[dir stringByAppendingPathComponent:@"ui_types.metal.inc"] encoding:NSUTF8StringEncoding error:NULL];
            NSString *code = [NSString stringWithContentsOfFile:[dir stringByAppendingPathComponent:@"shaders.metal.inc"] encoding:NSUTF8StringEncoding error:NULL];
            if (!types || !code) { fprintf(stderr, "no shaders under %s\n", argv[2]); return 2; }
            source = [types stringByAppendingString:code];
        }
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        NSWindow *win = [[NSWindow alloc] initWithContentRect:NSMakeRect(200, 200, 700, 560) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
        win.releasedWhenClosed = NO;
        win.title = kind;
        id<MTLDevice> dev = MTLCreateSystemDefaultDevice();
        id<MTLCommandQueue> queue = [dev newCommandQueue];
        CAMetalLayer *layer = [CAMetalLayer layer];
        layer.device = dev;
        layer.pixelFormat = MTLPixelFormatBGRA8Unorm_sRGB;
        layer.contentsScale = win.backingScaleFactor;
        layer.drawableSize = CGSizeMake(700 * win.backingScaleFactor, 560 * win.backingScaleFactor);
        win.contentView.layer = layer;
        win.contentView.wantsLayer = YES;

        NSError *err = nil;
        id<MTLLibrary> lib = [dev newLibraryWithSource:source options:nil error:&err];
        if (!lib) { fprintf(stderr, "%s: %s\n", kind.UTF8String, err.localizedDescription.UTF8String); return 1; }
        MTLRenderPipelineDescriptor *pd = [MTLRenderPipelineDescriptor new];
        pd.vertexFunction = [lib newFunctionWithName:names[0]];
        pd.fragmentFunction = [lib newFunctionWithName:names[1]];
        pd.colorAttachments[0].pixelFormat = layer.pixelFormat;
        bool dual = [kind isEqual:@"dual"] || [kind isEqual:@"quad"];
        if (dual || [kind isEqual:@"blend"] || bloods[kind]) {
            MTLBlendFactor to = dual ? MTLBlendFactorOneMinusSource1Alpha : MTLBlendFactorOneMinusSourceAlpha;
            pd.colorAttachments[0].blendingEnabled = YES;
            pd.colorAttachments[0].destinationRGBBlendFactor = to;
            pd.colorAttachments[0].destinationAlphaBlendFactor = to;
        }
        id<MTLRenderPipelineState> pso = [dev newRenderPipelineStateWithDescriptor:pd error:&err];
        if (!pso) { fprintf(stderr, "%s: %s\n", kind.UTF8String, err.localizedDescription.UTF8String); return 1; }
        // All zero: an instance without a size, no clip. The shaders read no further than this.
        id<MTLBuffer> zeros = [dev newBufferWithLength:65536 options:MTLResourceStorageModeShared];
        id<MTLTexture> (^texture)(MTLPixelFormat, NSUInteger) = ^(MTLPixelFormat f, NSUInteger side) {
            MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:f width:side height:side mipmapped:NO];
            td.storageMode = MTLStorageModePrivate;
            td.usage = MTLTextureUsageShaderRead | MTLTextureUsageRenderTarget;
            return [dev newTextureWithDescriptor:td];
        };
        bool samples = [kind isEqual:@"textures"] || [kind isEqual:@"glyph"] || [kind isEqual:@"blit"];
        id<MTLTexture> mono = samples ? texture(MTLPixelFormatR8Unorm, 2048) : nil, color = samples ? texture(MTLPixelFormatBGRA8Unorm, 1024) : nil;
        bool instanced = bloods[kind] != nil || [kind isEqual:@"array"];
        void (^draw)(void) = ^{
            @autoreleasepool {
                id<CAMetalDrawable> d = [layer nextDrawable];
                if (!d) return;
                id<MTLCommandBuffer> cb = [queue commandBuffer];
                if ([kind isEqual:@"blit"]) {
                    id<MTLBlitCommandEncoder> b = [cb blitCommandEncoder];
                    [b copyFromBuffer:zeros sourceOffset:0 sourceBytesPerRow:64 sourceBytesPerImage:64 * 32 sourceSize:MTLSizeMake(32, 32, 1)
                            toTexture:mono destinationSlice:0 destinationLevel:0 destinationOrigin:MTLOriginMake(0, 0, 0)];
                    [b endEncoding];
                }
                MTLRenderPassDescriptor *p = [MTLRenderPassDescriptor renderPassDescriptor];
                p.colorAttachments[0].texture = d.texture;
                p.colorAttachments[0].loadAction = MTLLoadActionClear;
                p.colorAttachments[0].storeAction = MTLStoreActionStore;
                id<MTLRenderCommandEncoder> e = [cb renderCommandEncoderWithDescriptor:p];
                [e setRenderPipelineState:pso];
                for (NSUInteger i = 0; i < 6; i++) {
                    [e setVertexBuffer:zeros offset:0 atIndex:i];
                    [e setFragmentBuffer:zeros offset:0 atIndex:i];
                }
                if (samples) { [e setFragmentTexture:mono atIndex:0]; [e setFragmentTexture:color atIndex:1]; }
                [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:instanced ? 6 : 3];
                [e endEncoding];
                [cb presentDrawable:d];
                [cb commit];
            }
        };
        [win makeKeyAndOrderFront:nil];
        [NSApp activate];
        const double t0 = CACurrentMediaTime();
        __block double drawing = 0.0;
        [NSTimer scheduledTimerWithTimeInterval:1.0 / 60.0 repeats:YES block:^(NSTimer *t) {
            (void)t;
            double at = CACurrentMediaTime() - t0;
            if (at < 7.0) draw();
            if (at >= 5.0 && drawing == 0.0) drawing = footprint_mb();
            if (at >= 12.0) { printf("%-10s drawing %6.1f MB   still %6.1f MB\n", kind.UTF8String, drawing, footprint_mb()); exit(0); }
        }];
        [NSApp run];
    }
    return 0;
}
