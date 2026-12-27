// In-process driver for a program of ours: fake drags and mouse events for its own window only.
#import <Cocoa/Cocoa.h>
#import <CoreImage/CoreImage.h>
#import <CoreImage/CIDetector.h>
#import <CoreImage/CIFeature.h>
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
// Each event of mine has a number, and the point it was made for is kept: a posted event goes by way of the screen, and comes back elsewhere when macOS has the window bent (Mission Control, another desktop sliding in).
static NSMutableArray<NSArray*>*g_sent; static IMP was_loc; static int g_bent; static double g_far; static char K;
static BOOL mine(NSEvent*e,NSPoint*p){ NSValue*v=objc_getAssociatedObject(e,&K); if(!v) return NO; *p=v.pointValue; return YES; }
// An event that comes out of the queue is known by its kind and its time (its number does not survive).
static void know(NSEvent*e){ for(NSUInteger i=0;i<g_sent.count;i++){ NSArray*a=g_sent[i]; if([a[0] intValue]==(int)e.type&&fabs([a[1] doubleValue]-e.timestamp)<0.0005){ objc_setAssociatedObject(e,&K,a[2],OBJC_ASSOCIATION_RETAIN); [g_sent removeObjectAtIndex:i]; return; } } }
static NSPoint raw(NSEvent*e){ return ((NSPoint(*)(id,SEL))was_loc)(e,@selector(locationInWindow)); }
static void mouse(NSEventType t,double x,double y,int n){ if(!g_sent) g_sent=[NSMutableArray array]; NSPoint p=at(x,y); double now=NSProcessInfo.processInfo.systemUptime; [g_sent addObject:@[@((int)t),@(now),[NSValue valueWithPoint:p]]]; [NSApp postEvent:[NSEvent mouseEventWithType:t location:p modifierFlags:0 timestamp:now windowNumber:W().windowNumber context:nil eventNumber:0 clickCount:n pressure:1] atStart:NO]; }
static int g_down; static int g_moves; static int g_begun; static NSString *g_out; static NSDragOperation g_op; static id g_src; static NSPasteboard *g_board; static NSString *g_file; static NSData *g_first; static NSString *g_press;
@interface DKSession : NSObject
@property(strong) NSPasteboard *draggingPasteboard;
@end
@implementation DKSession
@end

// Between the press and the release, as the program takes them from its queue: how often its window lost the keys.
static int g_wait,g_in,g_res,g_resall,g_keyp,g_actp,g_got,g_real; static double g_pt,g_rt; static IMP was_ign,was_act;
static double ms(void){ static double z; double n=clock_gettime_nsec_np(CLOCK_UPTIME_RAW)/1e6; if(!z) z=n; return n-z; }
static double idle(void){ return CGEventSourceSecondsSinceLastEventType(kCGEventSourceStateHIDSystemState,kCGAnyInputEventType); }
static void after(double s,dispatch_block_t b){ CFRunLoopTimerRef t=CFRunLoopTimerCreateWithHandler(NULL,CFAbsoluteTimeGetCurrent()+s,0,0,0,^(CFRunLoopTimerRef x){(void)x;b();}); CFRunLoopAddTimer(CFRunLoopGetMain(),t,kCFRunLoopCommonModes); CFRelease(t); }
static void walkax(id e,int d,void(^b)(id,int)){ if(d>40||!e) return; b(e,d); NSArray*k=nil; @try{ k=[e respondsToSelector:@selector(accessibilityChildren)]?[e accessibilityChildren]:nil; }@catch(NSException*x){} for(id c in k) walkax(c,d+1,b); }
static NSString *lab(id e){ NSMutableArray*a=[NSMutableArray array]; for(NSString*s in @[@"accessibilityLabel",@"accessibilityTitle",@"accessibilityValue"]) @try{ if([e respondsToSelector:NSSelectorFromString(s)]){ id v=[e valueForKey:s]; if([v isKindOfClass:NSString.class]&&[v length]&&![a containsObject:v]) [a addObject:v]; } }@catch(NSException*x){} return [a componentsJoinedByString:@" | "]; }
static NSRect place(id e){ NSRect r=[e respondsToSelector:@selector(accessibilityFrame)]?[e accessibilityFrame]:NSZeroRect; r=[W() convertRectFromScreen:r]; return [C() convertRect:r fromView:nil]; }
static id find(NSString*l,NSString*role){ __block id f=nil; walkax(C(),0,^(id e,int d){ (void)d; if(f) return; NSString*r=[e respondsToSelector:@selector(accessibilityRole)]?[e accessibilityRole]:@""; if([lab(e) hasPrefix:l]&&place(e).size.width>1&&(!role||[r containsString:role])) f=e; }); return f; }
static NSMutableArray<NSString*>*g_cmd; static void next(void);
// What the window hears when another program takes the keys, sent to it at random moments; whoever is at the Mac keeps the keys. Not the thing itself: no key status changes.
static double rnd(double a,double b){ return a+(b-a)*drand48(); }
static void tell(NSNotificationName n){ NSWindow*w=W(); if(w) [NSNotificationCenter.defaultCenter postNotificationName:n object:w]; }
static void steal(void){ after(rnd(.1,.7),^{ tell(NSWindowDidResignKeyNotification); after(rnd(.05,.25),^{ tell(NSWindowDidBecomeKeyNotification); steal(); }); }); }
static int loose(void){ __block int n=0; walkax(C(),0,^(id e,int d){ (void)d; NSString*r=[e respondsToSelector:@selector(accessibilityRole)]?[e accessibilityRole]:@""; if([r isEqual:@"AXButton"]&&[lab(e) hasPrefix:@"loose"]) n++; }); return n; }
// The window in front with the keys, as a click by hand would have made it. Never while a person is at the Mac.
static void front(void){ if(getenv("DK_FRONT")&&idle()>15&&!W().isKeyWindow){ ((void(*)(id,SEL,BOOL))was_ign)(NSApp,@selector(activateIgnoringOtherApps:),YES); [W() makeKeyAndOrderFront:nil]; } }
static NSString *state(void){ return [NSString stringWithFormat:@"press taken %d, key %d active %d, resigned in it %d%@, released %s, in the run %d, bent %d (%.0f points)",g_got,g_keyp,g_actp,g_res,g_rt>=0?[NSString stringWithFormat:@" (%.0f ms after the press)",g_rt]:@"",g_in?"NO":"yes",g_resall,g_bent,g_far]; }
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
 if([c isEqual:@"pull"]){ if(!spot(a[2],&x,&y)||!spot(a[3],&u,&v)) return 0; g_down=1; g_moves=0;
  if([a[1] isEqual:@"burst"]){ mouse(NSEventTypeLeftMouseDown,x,y,1); mouse(NSEventTypeLeftMouseDragged,u,v,1); mouse(NSEventTypeLeftMouseUp,u,v,1);  return 0.05; }
  if([a[1] isEqual:@"flick"]){ mouse(NSEventTypeLeftMouseDown,x,y,1); after(0.12,^{ mouse(NSEventTypeLeftMouseDragged,u,v,1); mouse(NSEventTypeLeftMouseUp,u,v,1);  }); return 0.2; }
  mouse(NSEventTypeLeftMouseDown,x,y,1); for(int i=1;i<=10;i++) after(0.04*i,^{ mouse(NSEventTypeLeftMouseDragged,x+(u-x)*i/10,y+(v-y)*i/10,1); }); after(0.55,^{ mouse(NSEventTypeLeftMouseUp,u,v,1);  }); return 0.65; }
 // out plain|woken FROM : press and one motion with the button held; woken: other events right behind the motion
 if([c isEqual:@"out"]){ if(!spot(a[2],&x,&y)) return 0; g_down=1; int n=g_begun; BOOL wk=[a[1] isEqual:@"woken"]; mouse(NSEventTypeLeftMouseDown,x,y,1); if(wk) for(int i=0;i<3;i++) [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:0 context:nil subtype:0 data1:0 data2:0] atStart:NO]; after(0.1,^{ mouse(NSEventTypeLeftMouseDragged,x+12,y+3,1); if(wk) for(int i=0;i<3;i++) [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:0 context:nil subtype:0 data1:0 data2:0] atStart:NO]; }); after(0.6,^{ say(@"out %@ at %@: %@",a[1],a[2],g_begun>n?@"a drag began":@"NO DRAG BEGAN"); g_down=0; mouse(NSEventTypeLeftMouseUp,x+12,y+3,1); }); return 0.8; }
 if([c isEqual:@"judge"]){ int was=loose(); g_got=0; g_bent=0; g_far=0; __block NSString*geo=nil,*geo2=nil; NSString*(^g)(void)=^{ id f=find([a[2] substringFromIndex:1],nil),t2=find([a[3] substringFromIndex:1],nil); NSRect p=f?place(f):NSZeroRect,q=t2?place(t2):NSZeroRect,w=W().frame; return [NSString stringWithFormat:@"window %.0f,%.0f %.0fx%.0f from-row %.0f,%.0f to-row %.0f,%.0f",w.origin.x,w.origin.y,w.size.width,w.size.height,NSMidX(p),NSMidY(p),NSMidX(q),NSMidY(q)]; }; g_real=0; front(); double w=[c length]?0.25:0; NSArray*b=@[@"pull",a[1],a[2],a[3]]; after(w,^{ geo=g(); run(b); }); after(w+([a[1] isEqual:@"slow"]?0.54:[a[1] isEqual:@"flick"]?0.11:0.0),^{ geo2=g(); }); __block double t9=0; __block void(^look)(void)=nil; look=^{ int n=loose(); t9+=0.1; if(n==was&&t9<5){ after(0.1,^{ look(); }); return; } say(@"J pull %@ %@ | %@ | real %d idle %.0f | %@%@",a[1],n==was-1?@"kept":(n==was?@"LOST":[NSString stringWithFormat:@"ODD %d to %d",was,n]),state(),g_real,idle(),geo,[geo isEqual:geo2]?@" | the same at the release":[@" | AT THE RELEASE " stringByAppendingString:geo2]); say(@"seen %.1f s after its end",t9); after(0.9,^{ g_wait=0; }); }; g_wait=1; after(w+0.9,^{ look(); }); return w+1.0; }
 // tap together|held LABEL EXPECTED : one click; kept when the page behind it is there
 if([c isEqual:@"tap"]){ if(find(a[3],nil)){ say(@"SKIP %@ already",a[3]); return 0; } g_got=0; g_bent=0; g_far=0; g_real=0; front(); BOOL h=[a[1] isEqual:@"held"]; after(0.2,^{ id e=find(a[2],@"Button"); if(!e){ say(@"NOT FOUND %@",a[2]); return; } NSRect r=place(e); double X=NSMidX(r),Y=NSMidY(r); g_down=1; mouse(NSEventTypeLeftMouseDown,X,Y,1); double p0=ms(); (void)p0;
   void(^u)(void)=^{ mouse(NSEventTypeLeftMouseUp,X,Y,1); }; if(h) after(0.1,u); else u(); });
  __block double t8=0; __block void(^lk)(void)=nil; g_wait=1; lk=^{ BOOL k=find(a[3],nil)!=nil; t8+=0.1; if(!k&&t8<5){ after(0.1,^{ lk(); }); return; } after(0.3,^{ g_wait=0; }); say(@"J tap-%@ %@ | %@ | real %d idle %.0f | %@",a[1],k?@"kept":@"LOST",state(),g_real,idle(),a[2]); if(!k){ id e=find(a[2],@"Button"); if(e) [(id)e accessibilityPerformPress]; } }; after(0.6,^{ lk(); }); return 0.8; }
 if([c isEqual:@"first"]){ g_first=nil; return 0; }
 if([c isEqual:@"ls"]){ say(@"in the folder: %@",[[[NSFileManager.defaultManager contentsOfDirectoryAtPath:a[1] error:nil] sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "]); return 0; }
 // take plain|woken|burst|slow FROM FOLDER copy|none : a whole drag out; the button stays held until the session's end
 if([c isEqual:@"take"]){ if(!spot(a[2],&x,&y)) return 0; g_out=a[3]; g_op=[a[4] isEqual:@"copy"]?NSDragOperationCopy:NSDragOperationNone; g_src=nil; g_board=nil; g_file=nil; g_down=1; int n=g_begun; NSString*m=a[1]; double t0=NSProcessInfo.processInfo.systemUptime;
  void(^noise)(void)=^{ for(int i=0;i<3;i++) [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:0 context:nil subtype:0 data1:0 data2:0] atStart:NO]; };
  mouse(NSEventTypeLeftMouseDown,x,y,1); if([m isEqual:@"woken"]) noise();
  if([m isEqual:@"burst"]) mouse(NSEventTypeLeftMouseDragged,x+30,y+20,1);
  else if([m isEqual:@"slow"]) for(int i=1;i<=10;i++) after(0.06*i,^{ if(g_begun==n) mouse(NSEventTypeLeftMouseDragged,x+3*i,y+2*i,1); });
  else after(0.1,^{ mouse(NSEventTypeLeftMouseDragged,x+12,y+3,1); if([m isEqual:@"woken"]) noise(); });
  (void)t0;
  after(1.6,^{ say(@"take %@ at %@: %@",m,a[2],g_begun>n?(g_begun==n+1?@"a drag began, once":@"MORE THAN ONE DRAG"):@"NO DRAG BEGAN"); g_down=0;
   if(g_src){ DKSession*z=[DKSession new]; z.draggingPasteboard=g_board; [g_src draggingSession:(NSDraggingSession*)z endedAtPoint:NSZeroPoint operation:g_op]; } else mouse(NSEventTypeLeftMouseUp,x+12,y+3,1); });
  after(2.2,^{ if(g_board) say(@"after its end the pasteboard holds %lu types",(unsigned long)g_board.types.count); [g_board releaseGlobally]; g_board=nil; g_out=nil; });
  return 2.4; }
 if([c isEqual:@"mark"]){ if(getenv("DK_STEAL")){ srand48(atoi(getenv("DK_STEAL"))); tell(NSWindowDidBecomeKeyNotification); steal(); } say(@"mark %@ %.3f window seen %d",a[1],clock_gettime_nsec_np(CLOCK_UPTIME_RAW)/1e9,(W().occlusionState&NSWindowOcclusionStateVisible)!=0); return 0; }
 if([c isEqual:@"quit"]){ [NSApp terminate:nil]; after(2,^{ exit(9); }); return 5; }
 say(@"unknown %@",c); return 0; }
static void next(void){ if(g_wait){ after(0.1,^{ next(); }); return; } if(!g_cmd.count) return; NSString*l=g_cmd[0]; [g_cmd removeObjectAtIndex:0]; double w=0; if(l.length){ @try{ w=run([l componentsSeparatedByString:@"\t"]); }@catch(NSException*x){ say(@"exception %@ in %@",x.reason,l); } } after(w+0.01,^{ next(); }); }
static void swap(Class c,SEL s,BOOL cls,id blk){ Method m=cls?class_getClassMethod(c,s):class_getInstanceMethod(c,s); if(m) method_setImplementation(m,imp_implementationWithBlock(blk)); }
__attribute__((constructor)) static void start(void){ const char*f=getenv("DRAGKIT"); if(!f) return; NSString*t=[NSString stringWithContentsOfFile:@(f) encoding:NSUTF8StringEncoding error:nil]; unsetenv("DYLD_INSERT_LIBRARIES");
 g_cmd=[[t componentsSeparatedByString:@"\n"] mutableCopy];
 { Method m=class_getInstanceMethod(NSApplication.class,@selector(nextEventMatchingMask:untilDate:inMode:dequeue:)); IMP was=method_getImplementation(m);
  method_setImplementation(m,imp_implementationWithBlock(^NSEvent*(NSApplication*me,NSEventMask k,NSDate*d,NSRunLoopMode o,BOOL q){ NSEvent*e=((NSEvent*(*)(id,SEL,NSEventMask,NSDate*,NSRunLoopMode,BOOL))was)(me,@selector(nextEventMatchingMask:untilDate:inMode:dequeue:),k,d,o,q);
   { NSPoint ip; if(e&&q&&(e.type==1||e.type==2||e.type==6)){ know(e); if(!mine(e,&ip)&&getenv("DK_EV")) say(@"not one of mine: type %d",(int)e.type); } if(e&&q&&mine(e,&ip)){ NSPoint o=raw(e); double d=hypot(o.x-ip.x,o.y-ip.y); if(d>2){ g_bent++; if(d>g_far) g_far=d; if(getenv("DK_EV")) say(@"bent: made for %.0f,%.0f came as %.0f,%.0f",ip.x,ip.y,o.x,o.y); } } } if(e&&q&&(e.type==NSEventTypeLeftMouseDown||e.type==NSEventTypeLeftMouseUp||e.type==NSEventTypeLeftMouseDragged)) { if(e.type==1){ g_in=1; g_res=0; g_rt=-1; g_got++; g_pt=ms(); g_keyp=W().isKeyWindow; g_actp=NSApp.isActive; } if(e.type==2){ g_in=0; after(0.03,^{ g_down=0; }); } } if(e&&q&&getenv("DK_EV")&&e.type<=6&&e.type!=5&&e.type!=3&&e.type!=4) say(@"%.0f ev %@ win %ld of %ld at %.0f,%.0f",ms(),e.type==1?@"DOWN":e.type==2?@"UP":@"drag",(long)e.windowNumber,(long)W().windowNumber,e.locationInWindow.x,e.locationInWindow.y); else if(e&&q&&(e.type==NSEventTypeMouseMoved||e.type==NSEventTypeMouseEntered||e.type==NSEventTypeMouseExited)) g_real++;  return e; })); }
{ Method m=class_getInstanceMethod(NSEvent.class,@selector(locationInWindow)); was_loc=method_getImplementation(m); if(!getenv("DK_RAW")) method_setImplementation(m,imp_implementationWithBlock(^NSPoint(NSEvent*e){ NSPoint p; return mine(e,&p)?p:raw(e); })); }
 was_ign=class_getMethodImplementation(NSApplication.class,@selector(activateIgnoringOtherApps:)); was_act=class_getMethodImplementation(NSApplication.class,@selector(activate));
 for(NSString*nn in @[NSWindowDidBecomeKeyNotification,NSWindowDidResignKeyNotification]) [NSNotificationCenter.defaultCenter addObserverForName:nn object:nil queue:nil usingBlock:^(NSNotification*n){ if(n.object!=W()) return; BOOL rs=[nn isEqual:NSWindowDidResignKeyNotification]; if(rs){ g_resall++; if(g_in){ g_res++; if(g_rt<0) g_rt=ms()-g_pt; } } if(getenv("DK_EV")) say(@"%.0f %@%@",ms(),rs?@"RESIGN":@"become",g_in?@" in a press":@""); }];
 // The window opens without taking the front from whoever works here.
 swap(NSApplication.class,@selector(activateIgnoringOtherApps:),NO,^(id me,BOOL b){(void)me;(void)b;}); swap(NSApplication.class,@selector(activate),NO,^(id me){(void)me;});
 // Whatever asks for the general clipboard in this program gets one of its own.
 swap(NSPasteboard.class,@selector(generalPasteboard),YES,^NSPasteboard*(id me){(void)me;return [NSPasteboard pasteboardWithName:@"org.vulti.blood.pull.test"];});
 // The button of the real mouse is not touched: only this program is told that it is held; no real drag session begins.
 swap(NSEvent.class,@selector(pressedMouseButtons),YES,^NSUInteger(id me){(void)me;return g_down?1u:0u;});
 swap(NSView.class,@selector(beginDraggingSessionWithItems:event:source:),NO,^id(id me,NSArray*i,NSEvent*e,id s){(void)me;(void)s; g_begun++; say(@"begin asked: %lu item(s), with event type %lu; NSApp's last is type %lu",(unsigned long)i.count,(unsigned long)e.type,(unsigned long)NSApp.currentEvent.type); 
  if(!g_out) return nil; id w=[(NSDraggingItem*)i.firstObject item]; g_src=s;
  g_board=[NSPasteboard pasteboardWithUniqueName]; [g_board clearContents]; BOOL ok=[g_board writeObjects:@[w]];
  NSMutableArray*ty=[NSMutableArray array]; for(NSPasteboardType p in g_board.types) [ty addObject:p]; say(@"offered on a pasteboard of my own (%s): %@",ok?"written":"NOT written",[ty componentsJoinedByString:@", "]);
  NSImage*im=[(NSDraggingItem*)i.firstObject imageComponents].firstObject.contents; NSRect fr=[(NSDraggingItem*)i.firstObject draggingFrame]; say(@"picture at the pointer: %@, frame %.0f by %.0f",im?@"yes":@"?",fr.size.width,fr.size.height);
  if([w isKindOfClass:NSFilePromiseProvider.class]){ NSFilePromiseProvider*p=w; NSString*n=[p.delegate filePromiseProvider:p fileNameForType:p.fileType]; NSData*b=[g_board dataForType:p.fileType];
   NSString*path=[g_out stringByAppendingPathComponent:[NSString stringWithFormat:@"%d-%@",g_begun,n]]; g_file=path;
   NSOperationQueue*q=[p.delegate respondsToSelector:@selector(operationQueueForFilePromiseProvider:)]?[p.delegate operationQueueForFilePromiseProvider:p]:NSOperationQueue.mainQueue;
   NSString*ft=p.fileType; if(g_op!=NSDragOperationNone) [q addOperationWithBlock:^{ [p.delegate filePromiseProvider:p writePromiseToURL:[NSURL fileURLWithPath:path] completionHandler:^(NSError*er){ NSData*d=[NSData dataWithContentsOfFile:path];
     dispatch_async(dispatch_get_main_queue(),^{ BOOL same=g_first&&[g_first isEqual:d]; if(!g_first) g_first=d; CIImage*ci=[CIImage imageWithData:d]; NSArray*fs=ci?[[CIDetector detectorOfType:CIDetectorTypeQRCode context:nil options:nil] featuresInImage:ci]:@[]; NSString*msg=fs.count?[(CIQRCodeFeature*)fs[0] messageString]:nil;
      say(@"file \"%@\" type %@: %@, %lu bytes, %.0f by %.0f, same as the bytes offered: %s, same as the first: %s, a QR code: %@",n,ft,er?er.localizedDescription:@"written",(unsigned long)d.length,ci.extent.size.width,ci.extent.size.height,[b isEqual:d]?"yes":"NO",same?"yes":"-",msg?[NSString stringWithFormat:@"yes, %lu characters, begins VULTI: %s",(unsigned long)msg.length,[msg hasPrefix:@"VULTI"]?"yes":"NO"]:@"no"); }); }]; }]; else say(@"file \"%@\" type %@: not asked for, let go over nothing",n,ft); }
  return [DKSession new];});
 [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskMouseMoved|NSEventMaskMouseEntered|NSEventMaskMouseExited|NSEventMaskScrollWheel handler:^NSEvent*(NSEvent*e){ g_moves++; return e; }];
 after(2.0,^{ if(getenv("DK_FRONT")||getenv("DK_TOP")) [W() orderFrontRegardless]; else [W() orderBack:nil]; next(); }); }
