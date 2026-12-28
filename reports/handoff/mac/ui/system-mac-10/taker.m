// The "other program": at random moments its small panel takes the keys, for a moment, then goes. It stops by itself after LIMIT seconds, and pauses while a person is at the Mac.
#import <Cocoa/Cocoa.h>
@interface P:NSPanel @end
@implementation P -(BOOL)canBecomeKeyWindow{return YES;} @end
static double idle(void){ return CGEventSourceSecondsSinceLastEventType(kCGEventSourceStateHIDSystemState,kCGAnyInputEventType); }
static double u(double a,double b){ return a+(b-a)*drand48(); }
int main(int c,char**v){ @autoreleasepool{ srand48(atoi(v[1])); double end=atof(v[2]); BOOL act=c>3&&!strcmp(v[3],"activate");
 [NSApplication sharedApplication]; NSApp.activationPolicy=NSApplicationActivationPolicyAccessory;
 P*p=[[P alloc] initWithContentRect:NSMakeRect(20,20,170,50) styleMask:NSWindowStyleMaskBorderless|(act?0:NSWindowStyleMaskNonactivatingPanel) backing:NSBackingStoreBuffered defer:NO]; p.level=NSFloatingWindowLevel; p.hidesOnDeactivate=NO; p.title=@"takes the keys";
 __block int n=0,got=0,skip=0; __block void(^go)(void); double t0=NSProcessInfo.processInfo.systemUptime;
 go=^{ if(NSProcessInfo.processInfo.systemUptime-t0>end){ printf("takes %d, had the keys %d, paused %d\n",n,got,skip); exit(0); }
  if(idle()<15){ skip++; dispatch_after(dispatch_time(0,1e9),dispatch_get_main_queue(),go); return; }
  n++; if(act) [NSApp activateIgnoringOtherApps:YES]; [p makeKeyAndOrderFront:nil];
  dispatch_after(dispatch_time(0,u(.08,.4)*1e9),dispatch_get_main_queue(),^{ if(p.isKeyWindow) got++; [p orderOut:nil]; if(act) [NSApp hide:nil]; dispatch_after(dispatch_time(0,u(.15,.9)*1e9),dispatch_get_main_queue(),go); }); };
 signal(SIGTERM,SIG_DFL); dispatch_async(dispatch_get_main_queue(),go); [NSApp run]; } }
