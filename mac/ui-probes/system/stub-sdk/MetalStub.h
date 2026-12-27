// What gputrace.h and parts.m use of Apple's Metal, QuartzCore, Mach and the Objective-C runtime, declared from their documentation
// by hand, so that check-stub.sh can type-check the two without an SDK. Proves nothing about what the real ones do.
#pragma once
#include "AppKitStub.h"
#include <unistd.h>
#pragma clang assume_nonnull begin
typedef void (*IMP)(void);
typedef struct objc_method *Method;
Class object_getClass(id _Nullable o);
Method _Nullable class_getInstanceMethod(Class _Nullable c, SEL s);
IMP method_getImplementation(Method m);
IMP method_setImplementation(Method m, IMP i);
IMP imp_implementationWithBlock(id b);
const char *sel_getName(SEL s);

typedef unsigned mach_msg_type_number_t; typedef int kern_return_t; typedef int *task_info_t; typedef unsigned mach_port_t;
typedef struct { uint64_t phys_footprint; int64_t ledger_tag_graphics_footprint; } task_vm_info_data_t;
enum { TASK_VM_INFO = 22, TASK_VM_INFO_COUNT = 93, KERN_SUCCESS = 0 };
mach_port_t mach_task_self(void);
kern_return_t task_info(mach_port_t t, unsigned f, task_info_t i, mach_msg_type_number_t *n);

#define DISPATCH_SOURCE_TYPE_TIMER 0
#define NSEC_PER_MSEC 1000000ull
typedef id dispatch_source_t;
dispatch_source_t dispatch_source_create(int t, uintptr_t h, unsigned long m, dispatch_queue_t _Nullable q);
void dispatch_source_set_timer(dispatch_source_t s, dispatch_time_t t, uint64_t i, uint64_t l);
void dispatch_source_set_event_handler(dispatch_source_t s, dispatch_block_t b);
void dispatch_source_cancel(dispatch_source_t s);
void dispatch_resume(dispatch_source_t s);

@interface NSObject (More)
- (BOOL)isEqual:(nullable id)o;
@end
@interface NSString (More)
+ (instancetype)stringWithFormat:(NSString *)f, ...;
- (BOOL)hasPrefix:(NSString *)s;
- (NSString *)substringFromIndex:(NSUInteger)i;
- (NSString *)stringByAppendingString:(NSString *)s;
@end
@interface NSArray<T> (More)
@property(nullable, readonly) T firstObject;
- (T)objectAtIndexedSubscript:(NSUInteger)i;
@end
@interface NSMutableArray<T> (More)
- (void)removeObjectAtIndex:(NSUInteger)i;
@end
@interface NSNumber (More)
@property(readonly) double doubleValue;
+ (NSNumber *)numberWithInt:(int)d;
@end
@interface NSProcessInfo (More)
@property(readonly, copy) NSArray<NSString *> *arguments;
@end
@interface NSURL (More)
+ (NSURL *)fileURLWithPath:(NSString *)p;
@end
@interface NSError (More)
@property(readonly, copy) NSString *localizedDescription;
@end
@interface NSApplication (More)
+ (NSApplication *)sharedApplication;
- (BOOL)setActivationPolicy:(NSInteger)p;
- (void)activate;
- (void)run;
@end
enum { NSApplicationActivationPolicyRegular = 0, NSWindowStyleMaskTitled = 1, NSBackingStoreBuffered = 2 };
@interface NSWindow (More)
- (instancetype)initWithContentRect:(NSRect)r styleMask:(NSUInteger)s backing:(NSUInteger)b defer:(BOOL)d;
@property(getter=isReleasedWhenClosed) BOOL releasedWhenClosed;
- (void)makeKeyAndOrderFront:(nullable id)s;
@end

typedef NSUInteger MTLResourceOptions, MTLBlendFactor;
enum { MTLPixelFormatR8Unorm = 10, MTLPixelFormatBGRA8Unorm_sRGB = 81, MTLTextureUsageShaderRead = 1, MTLTextureUsageRenderTarget = 4,
    MTLStorageModeShared = 0, MTLStorageModeManaged = 1, MTLStorageModePrivate = 2, MTLResourceStorageModeShared = 0, MTLLoadActionLoad = 1, MTLLoadActionClear = 2, MTLStoreActionStore = 1,
    MTLPrimitiveTypeTriangle = 3, MTLBlendFactorOne = 1, MTLBlendFactorOneMinusSourceAlpha = 5, MTLBlendFactorSource1Alpha = 17, MTLBlendFactorOneMinusSource1Alpha = 18 };
typedef struct { NSUInteger x, y, z; } MTLOrigin;
typedef struct { NSUInteger width, height, depth; } MTLSize;
typedef struct { MTLOrigin origin; MTLSize size; } MTLRegion;
MTLRegion MTLRegionMake2D(NSUInteger x, NSUInteger y, NSUInteger w, NSUInteger h);
MTLOrigin MTLOriginMake(NSUInteger x, NSUInteger y, NSUInteger z);
MTLSize MTLSizeMake(NSUInteger w, NSUInteger h, NSUInteger d);
typedef NSSize CGSize;
CGSize CGSizeMake(CGFloat w, CGFloat h);
@protocol MTLTexture <NSObject>
@property(readonly) NSUInteger width, height;
- (void)replaceRegion:(MTLRegion)r mipmapLevel:(NSUInteger)l withBytes:(const void *)b bytesPerRow:(NSUInteger)n;
@end
@protocol MTLBuffer <NSObject>
@property(readonly) void *contents;
@end
@protocol MTLFunction <NSObject>
@property(readonly) NSString *name;
@end
@protocol MTLLibrary <NSObject>
- (nullable id<MTLFunction>)newFunctionWithName:(NSString *)n;
@end
@protocol MTLRenderPipelineState <NSObject>
@end
@interface MTLRenderPipelineColorAttachmentDescriptor : NSObject
@property NSUInteger pixelFormat;
@property(getter=isBlendingEnabled) BOOL blendingEnabled;
@property MTLBlendFactor sourceRGBBlendFactor, sourceAlphaBlendFactor, destinationRGBBlendFactor, destinationAlphaBlendFactor;
@end
@interface MTLRenderPipelineColorAttachmentDescriptorArray : NSObject
- (MTLRenderPipelineColorAttachmentDescriptor *)objectAtIndexedSubscript:(NSUInteger)i;
@end
@interface MTLRenderPipelineDescriptor : NSObject
@property(nullable, strong) id<MTLFunction> vertexFunction, fragmentFunction;
@property(readonly) MTLRenderPipelineColorAttachmentDescriptorArray *colorAttachments;
@end
@interface MTLTextureDescriptor : NSObject
+ (MTLTextureDescriptor *)texture2DDescriptorWithPixelFormat:(NSUInteger)f width:(NSUInteger)w height:(NSUInteger)h mipmapped:(BOOL)m;
@property NSUInteger width, height, usage, storageMode;
@end
@interface MTLRenderPassColorAttachmentDescriptor : NSObject
@property(nullable, strong) id<MTLTexture> texture;
@property NSUInteger loadAction, storeAction;
@end
@interface MTLRenderPassColorAttachmentDescriptorArray : NSObject
- (MTLRenderPassColorAttachmentDescriptor *)objectAtIndexedSubscript:(NSUInteger)i;
@end
@interface MTLRenderPassDescriptor : NSObject
+ (MTLRenderPassDescriptor *)renderPassDescriptor;
@property(readonly) MTLRenderPassColorAttachmentDescriptorArray *colorAttachments;
@end
@protocol MTLCommandEncoder <NSObject>
- (void)endEncoding;
@end
@protocol MTLRenderCommandEncoder <MTLCommandEncoder>
- (void)setRenderPipelineState:(id<MTLRenderPipelineState>)p;
- (void)setVertexBuffer:(nullable id<MTLBuffer>)b offset:(NSUInteger)o atIndex:(NSUInteger)i;
- (void)setFragmentBuffer:(nullable id<MTLBuffer>)b offset:(NSUInteger)o atIndex:(NSUInteger)i;
- (void)setFragmentTexture:(nullable id<MTLTexture>)t atIndex:(NSUInteger)i;
- (void)drawPrimitives:(NSUInteger)t vertexStart:(NSUInteger)s vertexCount:(NSUInteger)n instanceCount:(NSUInteger)k;
@end
@protocol MTLBlitCommandEncoder <MTLCommandEncoder>
- (void)copyFromBuffer:(id<MTLBuffer>)b sourceOffset:(NSUInteger)o sourceBytesPerRow:(NSUInteger)r sourceBytesPerImage:(NSUInteger)m sourceSize:(MTLSize)s
             toTexture:(id<MTLTexture>)t destinationSlice:(NSUInteger)l destinationLevel:(NSUInteger)v destinationOrigin:(MTLOrigin)d;
@end
@protocol MTLDrawable <NSObject>
@end
@protocol CAMetalDrawable <MTLDrawable>
@property(readonly) id<MTLTexture> texture;
@end
@protocol MTLCommandBuffer <NSObject>
@property(nullable, readonly) NSError *error;
@property(readonly) double GPUStartTime, GPUEndTime, kernelStartTime, kernelEndTime;
- (nullable id<MTLBlitCommandEncoder>)blitCommandEncoder;
- (nullable id<MTLRenderCommandEncoder>)renderCommandEncoderWithDescriptor:(MTLRenderPassDescriptor *)p;
- (void)presentDrawable:(id<MTLDrawable>)d;
- (void)addCompletedHandler:(void (^)(id<MTLCommandBuffer>))h;
- (void)commit;
@end
@protocol MTLCommandQueue <NSObject>
- (nullable id<MTLCommandBuffer>)commandBuffer;
@end
@protocol MTLDevice <NSObject>
@property(readonly) BOOL hasUnifiedMemory;
- (nullable id<MTLCommandQueue>)newCommandQueue;
- (nullable id<MTLCommandQueue>)newCommandQueueWithMaxCommandBufferCount:(NSUInteger)n;
- (nullable id<MTLLibrary>)newLibraryWithURL:(NSURL *)u error:(NSError *_Nullable *_Nullable)e;
- (nullable id<MTLLibrary>)newLibraryWithData:(id)d error:(NSError *_Nullable *_Nullable)e;
- (nullable id<MTLRenderPipelineState>)newRenderPipelineStateWithDescriptor:(MTLRenderPipelineDescriptor *)p error:(NSError *_Nullable *_Nullable)e;
- (nullable id<MTLTexture>)newTextureWithDescriptor:(MTLTextureDescriptor *)t;
- (nullable id<MTLBuffer>)newBufferWithLength:(NSUInteger)n options:(MTLResourceOptions)o;
@end
id<MTLDevice> _Nullable MTLCreateSystemDefaultDevice(void) __attribute__((ns_returns_retained));
@interface CAMetalLayer : CALayer
@property(nullable, strong) id<MTLDevice> device;
@property NSUInteger pixelFormat;
@property CGSize drawableSize;
@property BOOL framebufferOnly;
- (nullable id<CAMetalDrawable>)nextDrawable;
@end
typedef struct CGContext *CGContextRef; typedef struct CGImage *CGImageRef;
enum { kCGImageAlphaPremultipliedFirst = 2, kCGBitmapByteOrder32Little = 2 << 12 };
CGColorSpaceRef CGColorSpaceCreateDeviceRGB(void);
CGContextRef _Nullable CGBitmapContextCreate(void *_Nullable d, size_t w, size_t h, size_t bits, size_t row, CGColorSpaceRef s, uint32_t info);
void CGContextSetRGBFillColor(CGContextRef _Nullable c, CGFloat r, CGFloat g, CGFloat b, CGFloat a);
void CGContextFillRect(CGContextRef _Nullable c, NSRect r);
NSRect CGRectMake(CGFloat x, CGFloat y, CGFloat w, CGFloat h);
CGImageRef _Nullable CGBitmapContextCreateImage(CGContextRef _Nullable c);
void CGImageRelease(CGImageRef _Nullable i);
void CGContextRelease(CGContextRef _Nullable c);
#pragma clang assume_nonnull end
