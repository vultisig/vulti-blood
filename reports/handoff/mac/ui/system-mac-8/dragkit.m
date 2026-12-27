// In-process driver for a program of ours: fake drags and mouse events for its own window only.
#import <Cocoa/Cocoa.h>
#include <objc/runtime.h>
#include <objc/message.h>
static NSWindow *W(void){ NSWindow *b=nil; for(NSWindow *w in NSApp.windows) if(w.isVisible&&w.contentView) for(NSView*v in w.contentView.subviews) if([NSStringFromClass(v.class) isEqual:@"UiMetalView"]&&(!b||w.frame.size.width*w.frame.size.height>b.frame.size.width*b.frame.size.height)) b=w; return b; }
static NSView *C(void){ for(NSView*v in W().contentView.subviews) if([NSStringFromClass(v.class) isEqual:@"UiMetalView"]) return v; return nil; }
static void say(NSString*f,...){ va_list a; va_start(a,f); NSString*s=[[NSString alloc] initWithFormat:f arguments:a]; va_end(a); fprintf(stderr,"dk %s\n",s.UTF8String); fflush(stderr); }
static NSPoint at(double x,double y){ return [C() convertPoint:NSMakePoint(x,y) toView:nil]; }
@interface DKDrag : NSObject <NSDraggingInfo>
@property NSPoint draggingLocation; @property(strong) NSPasteboard *draggingPasteboard; @property NSDraggingFormation draggingFormation; @property BOOL animatesToDestination; @property NSInteger numberOfValidItemsForDrop;
@end
@implementation DKDrag
- (NSWindow*)draggingDestinationWindow{return W();}
- (NSDragOperation)draggingSourceOperationMask{return NSDragOperationCopy;}
- (NSPoint)draggedImageLocation{return self.draggingLocation;}
- (NSImage*)draggedImage{return nil;}
- (id)draggingSource{return nil;}
- (NSInteger)draggingSequenceNumber{return 1;}
- (void)slideDraggedImageTo:(NSPoint)p{(void)p;}
- (NSArray<NSString*>*)namesOfPromisedFilesDroppedAtDestination:(NSURL*)u{(void)u;return nil;}
- (void)enumerateDraggingItemsWithOptions:(NSDraggingItemEnumerationOptions)o forView:(NSView*)v classes:(NSArray<Class>*)c searchOptions:(NSDictionary*)s usingBlock:(void(^)(NSDraggingItem*,NSInteger,BOOL*))b{(void)o;(void)v;(void)c;(void)s;(void)b;}
- (NSSpringLoadingHighlight)springLoadingHighlight{return NSSpringLoadingHighlightNone;}
- (void)resetSpringLoading{}
@end
static NSView *asks(double x,double y){ NSView*root=W().contentView.superview; SEL q=NSSelectorFromString(@"_hitTest:dragTypes:"); if(![root respondsToSelector:q]) return nil; NSPoint p=[root convertPoint:at(x,y) fromView:nil]; return ((NSView*(*)(id,SEL,NSPoint*,NSSet*))objc_msgSend)(root,q,&p,[NSSet setWithObject:NSPasteboardTypeFileURL]); }
static const char *op(NSDragOperation o){ return o==NSDragOperationNone?"no":"yes"; }
static void mouse(NSEventType t,double x,double y,int n){ [NSApp postEvent:[NSEvent mouseEventWithType:t location:at(x,y) modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:W().windowNumber context:nil eventNumber:0 clickCount:n pressure:1] atStart:NO]; }
static int g_down; static int g_begun; static IMP was_begin;
static void after(double s,dispatch_block_t b){ CFRunLoopTimerRef t=CFRunLoopTimerCreateWithHandler(NULL,CFAbsoluteTimeGetCurrent()+s,0,0,0,^(CFRunLoopTimerRef x){(void)x;b();}); CFRunLoopAddTimer(CFRunLoopGetMain(),t,kCFRunLoopCommonModes); CFRelease(t); }
static void walkax(id e,int d,void(^b)(id,int)){ if(d>40||!e) return; b(e,d); NSArray*k=nil; @try{ k=[e respondsToSelector:@selector(accessibilityChildren)]?[e accessibilityChildren]:nil; }@catch(NSException*x){} for(id c in k) walkax(c,d+1,b); }
static NSString *lab(id e){ NSMutableArray*a=[NSMutableArray array]; for(NSString*s in @[@"accessibilityLabel",@"accessibilityTitle",@"accessibilityValue"]) @try{ if([e respondsToSelector:NSSelectorFromString(s)]){ id v=[e valueForKey:s]; if([v isKindOfClass:NSString.class]&&[v length]&&![a containsObject:v]) [a addObject:v]; } }@catch(NSException*x){} return [a componentsJoinedByString:@" | "]; }
static NSRect place(id e){ NSRect r=[e respondsToSelector:@selector(accessibilityFrame)]?[e accessibilityFrame]:NSZeroRect; r=[W() convertRectFromScreen:r]; return [C() convertRect:r fromView:nil]; }
static id find(NSString*l,NSString*role){ __block id f=nil; walkax(C(),0,^(id e,int d){ (void)d; if(f) return; NSString*r=[e respondsToSelector:@selector(accessibilityRole)]?[e accessibilityRole]:@""; if([lab(e) hasPrefix:l]&&place(e).size.width>1&&(!role||[r containsString:role])) f=e; }); return f; }
static NSMutableArray<NSString*>*g_cmd; static void next(void);
static BOOL spot(NSString*s,double*x,double*y){ if([s hasPrefix:@"@"]){ id e=find([s substringFromIndex:1],nil); if(!e){ say(@"NOT FOUND %@",s); return NO; } NSRect r=place(e); *x=NSMidX(r); *y=NSMidY(r); return YES; } NSArray*p=[s componentsSeparatedByString:@","]; *x=[p[0] doubleValue]; *y=[p[1] doubleValue]; return YES; }
static double run(NSArray<NSString*>*a){ NSString*c=a[0]; double x=0,y=0,u=0,v=0;
 if([c isEqual:@"wait"]) return [a[1] doubleValue];
 if([c isEqual:@"say"]){ say(@"== %@",a[1]); return 0; }
 if([c isEqual:@"tree"]){ walkax(C(),0,^(id e,int d){ NSRect r=place(e); NSString*ro=[e respondsToSelector:@selector(accessibilityRole)]?[e accessibilityRole]:@"?"; say(@"%*s%@ [%.0f %.0f %.0f %.0f] %@",d,"",ro,r.origin.x,r.origin.y,r.size.width,r.size.height,lab(e)); }); return 0; }
 if([c isEqual:@"count"]){ __block int lo=0,dr=0; NSMutableArray*fo=[NSMutableArray array]; walkax(C(),0,^(id e,int d){ (void)d; NSString*r=[e respondsToSelector:@selector(accessibilityRole)]?[e accessibilityRole]:@""; NSString*l=lab(e); if(![r isEqual:@"AXButton"]) return; if([l hasPrefix:@"loose"]) lo++; if([l hasPrefix:@"drop"]) dr++; if([l hasPrefix:@"Alpha"]||[l hasPrefix:@"Beta"]) [fo addObject:l]; }); say(@"COUNT %@; loose rows %d, drop rows %d",[fo componentsJoinedByString:@"; "],lo,dr); return 0; }
 if([c isEqual:@"has"]){ say(@"%@: %@",a[1],find(a[1],nil)?@"there":@"not there"); return 0; }
 if([c isEqual:@"size"]){ [W() setContentSize:NSMakeSize([a[1] doubleValue],[a[2] doubleValue])]; return 0; }
 if([c isEqual:@"link"]){ [NSApp.delegate application:NSApp openURLs:@[[NSURL URLWithString:a[1]]]]; return 0; }
 if([c isEqual:@"focus"]){ id e=find(a[1],@"Text"); if(!e){ say(@"NOT FOUND %@",a[1]); return 0; } NSRect r=place(e); mouse(NSEventTypeLeftMouseDown,NSMidX(r),NSMidY(r),1); mouse(NSEventTypeLeftMouseUp,NSMidX(r),NSMidY(r),1); return 0; }
 if([c isEqual:@"type"]){ for(NSUInteger i=0;i<a[1].length;i++){ NSString*k=[a[1] substringWithRange:NSMakeRange(i,1)]; for(int t=0;t<2;t++) [NSApp postEvent:[NSEvent keyEventWithType:t?NSEventTypeKeyUp:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:W().windowNumber context:nil characters:k charactersIgnoringModifiers:k isARepeat:NO keyCode:0] atStart:NO]; } return 0; }
 if([c isEqual:@"click"]){ id e=find(a[1],@"Button"); if(!e){ say(@"NOT FOUND %@",a[1]); return 0; } NSRect r=place(e); mouse(NSEventTypeLeftMouseDown,NSMidX(r),NSMidY(r),1); mouse(NSEventTypeLeftMouseUp,NSMidX(r),NSMidY(r),1); return 0; }
 if([c isEqual:@"asks"]){ if(!spot(a[1],&x,&y)) return 0; NSView*f=asks(x,y); say(@"AppKit asks %@ about files at %.0f,%.0f",f?NSStringFromClass(f.class):@"no view",x,y); return 0; }
 // drop quick|slow SPOT path...   as AppKit: the last answer before the button is let go decides
 if([c isEqual:@"drop"]||[c isEqual:@"over"]){ if(!spot(a[2],&x,&y)) return 0; NSView*f=asks(x,y); if(!f){ say(@"drop %@: AppKit asks no view: refused",a[1]); return 0; }
  NSPasteboard*b=[NSPasteboard pasteboardWithUniqueName]; [b clearContents]; NSMutableArray*us=[NSMutableArray array]; for(NSUInteger i=3;i<a.count;i++) [us addObject:[NSURL fileURLWithPath:a[i]]]; [b writeObjects:us];
  DKDrag*d=[DKDrag new]; d.draggingLocation=at(x,y); d.draggingPasteboard=b; NSString*who=NSStringFromClass(f.class); BOOL drops=[c isEqual:@"drop"];
  NSDragOperation o=[(id)f draggingEntered:d];
  void(^end)(NSString*)=^(NSString*said){ NSDragOperation l=[(id)f draggingUpdated:d]; BOOL t=NO; if(l!=NSDragOperationNone&&drops) t=[(id)f performDragOperation:d]; else [(id)f draggingExited:d]; say(@"%@ %@ at %@ on %@: %@, at the end %s%@",c,a[1],a[2],who,said,op(l),drops?(l==NSDragOperationNone?@", FLEW BACK":(t?@", taken":@", NOT TAKEN")):@""); };
  if([a[1] isEqual:@"quick"]){ end([NSString stringWithFormat:@"entered %s",op(o)]); return 0.05; }
  __block NSMutableString*s=[NSMutableString stringWithFormat:@"entered %s",op(o)]; for(int i=1;i<=12;i++) after(0.05*i,^{ [s appendFormat:@" %s",op([(id)f draggingUpdated:d])]; }); after(0.65,^{ end(s); }); return 0.75; }
 // pull burst|slow FROM TO : press, motion, release of the left button inside the window
 if([c isEqual:@"pull"]){ if(!spot(a[2],&x,&y)||!spot(a[3],&u,&v)) return 0; 
  if([a[1] isEqual:@"burst"]){ mouse(NSEventTypeLeftMouseDown,x,y,1); mouse(NSEventTypeLeftMouseDragged,u,v,1); mouse(NSEventTypeLeftMouseUp,u,v,1); return 0.05; }
  if([a[1] isEqual:@"flick"]){ mouse(NSEventTypeLeftMouseDown,x,y,1); after(0.12,^{ mouse(NSEventTypeLeftMouseDragged,u,v,1); mouse(NSEventTypeLeftMouseUp,u,v,1); }); return 0.2; }
  mouse(NSEventTypeLeftMouseDown,x,y,1); for(int i=1;i<=10;i++) after(0.04*i,^{ mouse(NSEventTypeLeftMouseDragged,x+(u-x)*i/10,y+(v-y)*i/10,1); }); after(0.55,^{ mouse(NSEventTypeLeftMouseUp,u,v,1); }); return 0.65; }
 // out plain|woken FROM : press and one motion with the button held; woken: other events right behind the motion
 if([c isEqual:@"out"]){ if(!spot(a[2],&x,&y)) return 0; g_down=1; int n=g_begun; BOOL wk=[a[1] isEqual:@"woken"]; mouse(NSEventTypeLeftMouseDown,x,y,1); if(wk) for(int i=0;i<3;i++) [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:0 context:nil subtype:0 data1:0 data2:0] atStart:NO]; after(0.1,^{ mouse(NSEventTypeLeftMouseDragged,x+12,y+3,1); if(wk) for(int i=0;i<3;i++) [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:0 context:nil subtype:0 data1:0 data2:0] atStart:NO]; }); after(0.6,^{ say(@"out %@ at %@: %@",a[1],a[2],g_begun>n?@"a drag began":@"NO DRAG BEGAN"); g_down=0; mouse(NSEventTypeLeftMouseUp,x+12,y+3,1); }); return 0.8; }
 if([c isEqual:@"quit"]){ [NSApp terminate:nil]; after(2,^{ exit(9); }); return 5; }
 say(@"unknown %@",c); return 0; }
static void next(void){ if(!g_cmd.count) return; NSString*l=g_cmd[0]; [g_cmd removeObjectAtIndex:0]; double w=0; if(l.length){ @try{ w=run([l componentsSeparatedByString:@"\t"]); }@catch(NSException*x){ say(@"exception %@ in %@",x.reason,l); } } after(w+0.01,^{ next(); }); }
static void swap(Class c,SEL s,BOOL cls,id blk){ Method m=cls?class_getClassMethod(c,s):class_getInstanceMethod(c,s); if(m) method_setImplementation(m,imp_implementationWithBlock(blk)); }
__attribute__((constructor)) static void start(void){ const char*f=getenv("DRAGKIT"); if(!f) return; NSString*t=[NSString stringWithContentsOfFile:@(f) encoding:NSUTF8StringEncoding error:nil]; unsetenv("DYLD_INSERT_LIBRARIES");
 g_cmd=[[t componentsSeparatedByString:@"\n"] mutableCopy];
 // The window opens without taking the front from whoever works here.
 swap(NSApplication.class,@selector(activateIgnoringOtherApps:),NO,^(id me,BOOL b){(void)me;(void)b;}); swap(NSApplication.class,@selector(activate),NO,^(id me){(void)me;});
 // The button of the real mouse is not touched: only this program is told that it is held; no real drag session begins.
 swap(NSEvent.class,@selector(pressedMouseButtons),YES,^NSUInteger(id me){(void)me;return g_down?1u:0u;});
 swap(NSView.class,@selector(beginDraggingSessionWithItems:event:source:),NO,^id(id me,NSArray*i,NSEvent*e,id s){(void)me;(void)s; g_begun++; say(@"begin asked: %lu item(s), with event type %lu; NSApp's last is type %lu",(unsigned long)i.count,(unsigned long)e.type,(unsigned long)NSApp.currentEvent.type); return nil;});
 after(2.0,^{ [W() orderFrontRegardless]; next(); }); }
