// Reads the memory macOS charges this process for graphics, 50 times a second on a thread of its own, and prints a line when it
// changed or when something was said. Shared by parts.m and probe.m. Nothing here draws or keeps anything of Metal's.
#pragma once
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#include <mach/mach.h>
#include <math.h>
#include <pthread.h>
#include <stdio.h>
#include <unistd.h>

typedef struct { double graphics, footprint; } GtMemory;
static double g_gt_t0;
static double g_gt_low, g_gt_high, g_gt_sum, g_gt_n; // graphics since gt_window
static pthread_mutex_t g_gt_mu = PTHREAD_MUTEX_INITIALIZER;

static GtMemory gt_memory(void) {
    task_vm_info_data_t i = { 0 };
    mach_msg_type_number_t n = TASK_VM_INFO_COUNT;
    if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&i, &n) != KERN_SUCCESS) return (GtMemory){ -1, -1 };
    return (GtMemory){ (double)i.ledger_tag_graphics_footprint / 1048576.0, (double)i.phys_footprint / 1048576.0 };
}
static void gt_say(const char *what) {
    GtMemory m = gt_memory();
    pthread_mutex_lock(&g_gt_mu);
    printf("%8.0f ms  %7.1f MB graphics  %7.1f MB in all  %s\n", (CACurrentMediaTime() - g_gt_t0) * 1000.0, m.graphics, m.footprint, what);
    fflush(stdout);
    pthread_mutex_unlock(&g_gt_mu);
}
static void *gt_loop(void *quiet) {
    double last = -1;
    for (;;) {
        double g = gt_memory().graphics;
        pthread_mutex_lock(&g_gt_mu);
        if (g < g_gt_low) g_gt_low = g;
        if (g > g_gt_high) g_gt_high = g;
        g_gt_sum += g; g_gt_n += 1;
        pthread_mutex_unlock(&g_gt_mu);
        if (!quiet && fabs(g - last) >= 1.0) { gt_say(g > last ? "  up" : "  down"); last = g; }
        usleep(20000);
    }
    return NULL;
}
static void gt_window(void) {
    double g = gt_memory().graphics;
    pthread_mutex_lock(&g_gt_mu);
    g_gt_low = g_gt_high = g_gt_sum = g;
    g_gt_n = 1;
    pthread_mutex_unlock(&g_gt_mu);
}
static void gt_start(bool quiet) {
    g_gt_t0 = CACurrentMediaTime();
    gt_window();
    pthread_t t;
    if (pthread_create(&t, NULL, gt_loop, quiet ? (void *)1 : NULL) == 0) pthread_detach(t);
}

// ---- What a program makes of Metal, said as it makes it ----

// The results go through as bare pointers, so that ARC neither keeps nor lets go of what a method hands over: a `new..` method's
// result is the caller's already, an encoder's is not, and both stay so.
typedef void *GtRaw;
static void gt_wrap(Class c, SEL sel, id (^make)(IMP was)) {
    Method m = class_getInstanceMethod(c, sel);
    if (!m) { printf("trace: no %s\n", sel_getName(sel)); return; }
    method_setImplementation(m, imp_implementationWithBlock(make(method_getImplementation(m))));
}
__attribute__((unused)) static void gt_watch_metal(void) {
    @autoreleasepool {
        id<MTLDevice> dev = MTLCreateSystemDefaultDevice();
        id<MTLCommandQueue> queue = [dev newCommandQueue];
        Class d = object_getClass(dev), b = object_getClass([queue commandBuffer]);
        gt_say("a device and an empty queue of the trace's own");
        SEL s1 = @selector(newCommandQueue);
        gt_wrap(d, s1, ^id(IMP was) { return ^GtRaw(id me) {
            GtRaw made = ((GtRaw (*)(id, SEL))was)(me, s1);
            gt_say("queue");
            return made; }; });
        SEL s2 = @selector(newLibraryWithData:error:);
        gt_wrap(d, s2, ^id(IMP was) { return ^GtRaw(id me, id data, void *e) {
            GtRaw made = ((GtRaw (*)(id, SEL, id, void *))was)(me, s2, data, e);
            gt_say("shader library");
            return made; }; });
        SEL s3 = @selector(newRenderPipelineStateWithDescriptor:error:);
        gt_wrap(d, s3, ^id(IMP was) { return ^GtRaw(id me, MTLRenderPipelineDescriptor *pd, void *e) {
            GtRaw made = ((GtRaw (*)(id, SEL, id, void *))was)(me, s3, pd, e);
            gt_say([NSString stringWithFormat:@"pipeline %@", pd.fragmentFunction.name].UTF8String);
            return made; }; });
        SEL s4 = @selector(newTextureWithDescriptor:);
        gt_wrap(d, s4, ^id(IMP was) { return ^GtRaw(id me, MTLTextureDescriptor *td) {
            GtRaw made = ((GtRaw (*)(id, SEL, id))was)(me, s4, td);
            gt_say([NSString stringWithFormat:@"texture %lu by %lu", (unsigned long)td.width, (unsigned long)td.height].UTF8String);
            return made; }; });
        SEL s5 = @selector(newBufferWithLength:options:);
        gt_wrap(d, s5, ^id(IMP was) { return ^GtRaw(id me, NSUInteger n, NSUInteger o) {
            GtRaw made = ((GtRaw (*)(id, SEL, NSUInteger, NSUInteger))was)(me, s5, n, o);
            if (n >= 65536) gt_say([NSString stringWithFormat:@"buffer of %lu KB", (unsigned long)(n >> 10)].UTF8String);
            return made; }; });
        // Passes are many: the first ten of each kind.
        __block int copies = 0, renders = 0;
        SEL s6 = @selector(blitCommandEncoder);
        gt_wrap(b, s6, ^id(IMP was) { return ^GtRaw(id me) {
            if (copies++ < 10) gt_say("copy pass");
            return ((GtRaw (*)(id, SEL))was)(me, s6); }; });
        SEL s7 = @selector(renderCommandEncoderWithDescriptor:);
        gt_wrap(b, s7, ^id(IMP was) { return ^GtRaw(id me, MTLRenderPassDescriptor *p) {
            id<MTLTexture> into = p.colorAttachments[0].texture;
            if (renders++ < 10) gt_say([NSString stringWithFormat:@"render pass into %lu by %lu", (unsigned long)into.width, (unsigned long)into.height].UTF8String);
            return ((GtRaw (*)(id, SEL, id))was)(me, s7, p); }; });
    }
}
