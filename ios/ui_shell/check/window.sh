#!/bin/sh
# window.sh [DIR]     main.m's scene and app delegate, as they stand there, run on Linux against a made up UIKit: one window in every start, also where iOS brings back the
# window session of another app of the same id, whose delegate is not here; and what iOS says later (left, back, locked, a link) reaches ours, the cover above all.
# The made up UIKit sends everything to the scene's delegate and to nobody else, as Apple describes it. That iOS really does so, and in which order, only iOS shows.
# M=<main.m> tries another one; without it the broken copies below are tried too. It wants clang and GCC's Objective-C runtime (gobjc).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
m=${M:-$here/../main.m}
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/phone-window.XXXXXXXX"); trap 'rm -rf "$d"' EXIT
cat > "$d/kit.h" <<'OBJC'
#include <objc/objc.h>
#include <objc/runtime.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
typedef unsigned long NSUInteger; typedef double CGFloat; typedef NSUInteger UIBackgroundTaskIdentifier; typedef CGFloat UIWindowLevel;
#define nil ((id)0)
#define NSEC_PER_MSEC 1000000ull
#define NSEC_PER_SEC 1000000000ull
#define clock_gettime_nsec_np(c) (++ticks * NSEC_PER_MSEC)
#define CLOCK_MONOTONIC_RAW 4
static uint64_t ticks;
@interface NSObject { Class isa; } + (id)new; + (id)alloc; - (id)init; - (id)retain; - (void)release; - (BOOL)isKindOfClass:(Class)c; + (Class)class; - (BOOL)respondsToSelector:(SEL)s; @end
@interface NSString : NSObject { const char *c; unsigned n; } - (BOOL)isEqualToString:(NSString *)o; @end
@interface NSConstantString : NSString @end
@interface NSData : NSObject @end
@interface NSDictionary : NSObject @end
@interface NSArray : NSObject { @public id all[16]; NSUInteger n; } - (void)add:(id)x; - (void)drop:(id)x; - (NSUInteger)countByEnumeratingWithState:(void *)s objects:(id *)b count:(NSUInteger)k; @end
@interface NSSet : NSArray + (NSSet *)setWithObject:(id)x; @end
@interface NSNotification : NSObject { @public NSString *name; id what; } @property(readonly) id object; @end
@interface NSNotificationCenter : NSObject + (NSNotificationCenter *)defaultCenter; - (id)addObserverForName:(NSString *)n object:(id)o queue:(id)q usingBlock:(void (^)(NSNotification *))b; - (void)post:(NSString *)n from:(id)x; @end
extern NSString *UISceneWillConnectNotification, *UIApplicationProtectedDataWillBecomeUnavailable, *UIWindowSceneSessionRoleApplication;
enum { UISceneActivationStateUnattached = -1, UISceneActivationStateForegroundActive, UISceneActivationStateForegroundInactive, UISceneActivationStateBackground }; enum { UIBackgroundTaskInvalid = 0, UIWindowLevelAlert = 2000, UIUserInterfaceStyleDark = 2 };
@class UIScene, UIWindowScene, UISceneSession, UISceneConnectionOptions, UIApplication, UIWindow;
@protocol UIApplicationDelegate @end
@protocol UISceneDelegate @end
@protocol UIWindowSceneDelegate <UISceneDelegate> @end
@interface UIResponder : NSObject @end
@interface UITraitCollection : NSObject { NSUInteger userInterfaceStyle; } @property NSUInteger userInterfaceStyle; @end
@interface UIColor : NSObject + (UIColor *)colorWithRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a; + (UIColor *)colorWithDynamicProvider:(UIColor *(^)(UITraitCollection *))f; @end
@interface UIView : UIResponder { UIColor *backgroundColor; BOOL hidden; } @property(assign) UIColor *backgroundColor; @property BOOL hidden; - (void)layoutIfNeeded; @end
@interface UIViewController : UIResponder { @public UIView *view; int asked; } - (UIView *)view; @end
@interface UIWindow : UIView { UIWindowScene *windowScene; UIViewController *rootViewController; UIWindowLevel windowLevel; } @property(assign) UIWindowScene *windowScene; @property(assign) UIViewController *rootViewController; @property UIWindowLevel windowLevel; - (id)initWithWindowScene:(UIWindowScene *)s; - (void)makeKeyAndVisible; @end
@interface UISceneSession : NSObject { NSString *role; } @property(assign) NSString *role; @end
@interface UIScene : UIResponder { long activationState; UISceneSession *session; id<UISceneDelegate> delegate; } @property long activationState; @property(assign) UISceneSession *session; @property(assign) id<UISceneDelegate> delegate; @end
@interface UIWindowScene : UIScene { NSArray *windows; } @property(assign) NSArray *windows; @end
@interface NSUserActivity : NSObject @end
@interface UISceneConnectionOptions : NSObject { NSSet *URLContexts, *userActivities; } @property(assign) NSSet *URLContexts, *userActivities; @end
@interface UIOpenURLContext : NSObject @end
@interface UIApplication : NSObject + (UIApplication *)sharedApplication; - (NSSet *)connectedScenes; - (NSUInteger)beginBackgroundTaskWithName:(NSString *)n expirationHandler:(void (^)(void))b; - (void)endBackgroundTask:(NSUInteger)t; @end
@interface CATransaction : NSObject + (void)begin; + (void)commit; + (void)flush; + (void)setDisableActions:(BOOL)y; @end
typedef void (^Later)(void);
#define DISPATCH_TIME_NOW 0
#define dispatch_time(a, b) (b)
#define dispatch_get_main_queue() 0
void dispatch_after(uint64_t ns, int q, Later b);
#define dispatch_async(q, b) dispatch_after(0, q, b)
enum { OBJC_ASSOCIATION_RETAIN_NONATOMIC = 1 };
id objc_getAssociatedObject(id x, const void *k); void objc_setAssociatedObject(id x, const void *k, id v, int how);
// Blood's half, recorded.
enum { Foreground = 5, SetupLink = 8, Away = 26, Covers = 27 };
@interface BloodView : UIView { @public int said[64]; int n; BOOL away; } - (uint64_t)handle; @property(nonatomic) BOOL away; - (void)wake; - (void)post:(int)what bytes:(NSData *)b; @end
@interface Page : UIViewController { @public BloodView *b; int links, codes; } - (BloodView *)blood; - (void)receiveSetup:(NSSet *)c; - (void)receiveActivities:(NSSet *)a; - (void)takeSetup:(Page *)o; - (void)deliverSetup; @end
static uint64_t leftAt; static BOOL phoneLocked, timeIsUp;
static NSData *howLong(void) { return nil; }
static BOOL vulti_ios_shows(uint64_t h) { return 1; }
static BOOL vulti_ios_busy(uint64_t h) { return 0; }
static void vulti_ios_left(uint64_t h) { }
OBJC
cat > "$d/kit.m" <<'OBJC'
// Blocks, as their own ABI says: enough for blocks that are kept and called.
void *_NSConcreteStackBlock[32], *_NSConcreteGlobalBlock[32], *_NSConcreteMallocBlock[32];
struct Block { void *isa; int flags, reserved; void (*invoke)(void); struct { unsigned long reserved, size; void (*copy)(void *, void *); void (*dispose)(void *); } *d; };
void *_Block_copy(const void *from) { const struct Block *b = from; if (!b || b->isa != _NSConcreteStackBlock) return (void *)from; struct Block *c = malloc(b->d->size); memcpy(c, b, b->d->size); c->isa = _NSConcreteMallocBlock; if (b->flags & 1 << 25) b->d->copy(c, (void *)b); return c; }
void _Block_release(const void *b) { }
void _Block_object_assign(void *to, const void *from, int how) { *(const void **)to = (how & 7) == 7 ? _Block_copy(from) : from; }
void _Block_object_dispose(const void *b, int how) { }
// Nothing is ever freed here.
@implementation NSObject
+ (id)alloc { return class_createInstance(self, 0); } + (id)new { return [[self alloc] init]; } - (id)init { return self; } - (id)retain { return self; } - (void)release { } + (Class)class { return self; }
- (BOOL)isKindOfClass:(Class)c { for (Class k = object_getClass(self); k; k = class_getSuperclass(k)) if (k == c) return YES; return NO; }
- (BOOL)respondsToSelector:(SEL)s { return class_respondsToSelector(object_getClass(self), s); }
@end
@implementation NSString - (BOOL)isEqualToString:(NSString *)o { return self == o || (o && n == o->n && !memcmp(c, o->c, n)); } @end
@implementation NSConstantString @end
@implementation NSData @end
@implementation NSDictionary @end
@implementation NSArray - (void)add:(id)x { all[n++] = x; } - (void)drop:(id)x { for (NSUInteger i = 0; i < n; i++) if (all[i] == x) { all[i] = all[--n]; return; } }
- (NSUInteger)countByEnumeratingWithState:(void *)s objects:(id *)b count:(NSUInteger)k { struct { unsigned long state; id *items; unsigned long *changed; unsigned long extra[5]; } *t = s; static unsigned long same; if (t->state) return 0; t->state = 1; t->items = all; t->changed = &same; return n; }
@end
void objc_enumerationMutation(id x) { abort(); }
@implementation NSSet + (NSSet *)setWithObject:(id)x { NSSet *s = [self new]; [s add:x]; return s; } @end
@implementation NSNotification - (id)object { return what; } @end
static struct { NSString *name; void (^b)(NSNotification *); } hears[256]; static int heard;
@implementation NSNotificationCenter
+ (NSNotificationCenter *)defaultCenter { static id c; if (!c) c = [self new]; return c; }
- (id)addObserverForName:(NSString *)n object:(id)o queue:(id)q usingBlock:(void (^)(NSNotification *))b { hears[heard].name = n; hears[heard++].b = _Block_copy(b); return self; }
- (void)post:(NSString *)n from:(id)x { NSNotification *m = [NSNotification new]; m->name = n; m->what = x; for (int i = 0; i < heard; i++) if ([hears[i].name isEqualToString:n]) hears[i].b(m); }
@end
NSString *UISceneWillConnectNotification = @"connect", *UIApplicationProtectedDataWillBecomeUnavailable = @"locks", *UIWindowSceneSessionRoleApplication = @"app";
static NSSet *there;
@implementation UIResponder @end
@implementation UITraitCollection @synthesize userInterfaceStyle; @end
@implementation UIColor + (UIColor *)colorWithRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a { return [self new]; } + (UIColor *)colorWithDynamicProvider:(UIColor *(^)(UITraitCollection *))f { return f([UITraitCollection new]); } @end
@implementation UIView @synthesize backgroundColor, hidden; - (void)layoutIfNeeded { } @end
@implementation UIViewController - (UIView *)view { asked++; if (!view) view = [UIView new]; return view; } @end
@implementation UIWindow @synthesize rootViewController, windowLevel;
- (UIWindowScene *)windowScene { return windowScene; } - (void)setWindowScene:(UIWindowScene *)s { [windowScene.windows drop:self]; windowScene = s; [s.windows add:self]; }
- (id)initWithWindowScene:(UIWindowScene *)s { self.windowScene = s; self.hidden = YES; return self; } - (void)makeKeyAndVisible { self.hidden = NO; }
@end
@implementation UISceneSession @synthesize role; @end
static BOOL deaf;       // a scene that takes no other delegate
@implementation UIScene @synthesize activationState, session; - (id)delegate { return delegate; } - (void)setDelegate:(id)d { if (!deaf) delegate = d; } @end
@implementation UIWindowScene @synthesize windows; @end
@implementation NSUserActivity @end
@implementation UISceneConnectionOptions @synthesize URLContexts, userActivities; @end
@implementation UIOpenURLContext @end
@implementation UIApplication + (UIApplication *)sharedApplication { static id a; if (!a) a = [self new]; return a; } - (NSSet *)connectedScenes { return there; } - (NSUInteger)beginBackgroundTaskWithName:(NSString *)n expirationHandler:(void (^)(void))b { return 7; } - (void)endBackgroundTask:(NSUInteger)t { } @end
@implementation CATransaction + (void)begin { } + (void)commit { } + (void)flush { } + (void)setDisableActions:(BOOL)y { } @end
static struct { id x; const void *k; id v; } tied[256]; static int ties;
id objc_getAssociatedObject(id x, const void *k) { for (int i = ties; i--;) if (tied[i].x == x && tied[i].k == k) return tied[i].v; return nil; }
void objc_setAssociatedObject(id x, const void *k, id v, int how) { tied[ties].x = x; tied[ties].k = k; tied[ties++].v = v; }
static int views;
static Later waits[64]; static int wait;
void dispatch_after(uint64_t ns, int q, Later b) { waits[wait++] = _Block_copy(b); }
static void later(void) { int n = wait; Later now[64]; memcpy(now, waits, sizeof now); wait = 0; for (int i = 0; i < n; i++) now[i](); }
@implementation BloodView @synthesize away; - (uint64_t)handle { return 1; } - (void)wake { } - (void)post:(int)what bytes:(NSData *)b { said[n++] = what; } @end
@implementation Page - (BloodView *)blood { if (!b) { b = [BloodView new]; views++; } return b; } - (void)receiveSetup:(NSSet *)c { if (c) links += (int)c->n; } - (void)receiveActivities:(NSSet *)a { if (a) codes += (int)a->n; } - (void)takeSetup:(Page *)o { } - (void)deliverSetup { } @end
OBJC
cat > "$d/run.m" <<'OBJC'
// Another app's delegate, whose session came back: it may even put up a window of its own.
@interface Other : UIResponder <UIWindowSceneDelegate> { @public int told; UIWindow *mine; } @end
@implementation Other
- (void)scene:(UIScene *)s willConnectToSession:(UISceneSession *)x options:(UISceneConnectionOptions *)o { UIWindow *w = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)s]; w.rootViewController = [UIViewController new]; [w makeKeyAndVisible]; mine = w; }
- (void)sceneDidBecomeActive:(UIScene *)s { told++; } - (void)sceneWillResignActive:(UIScene *)s { told++; } - (void)sceneDidEnterBackground:(UIScene *)s { told++; }
@end
static int bad; static const char *way;
#define IS(x) do { if (!(x)) { printf("window: %s: %s\n", way, #x); bad++; } } while (0)
static UIWindowScene *scene_of(NSString *role) { UIWindowScene *s = [UIWindowScene new]; there = [NSSet new]; [there add:s]; leftAt = 0; views = 0; s.windows = [NSArray new]; s.session = [UISceneSession new]; s.session.role = role; s.activationState = UISceneActivationStateUnattached; return s; }
static NSSet *link(void) { NSSet *s = [NSSet new]; [s add:[UIOpenURLContext new]]; return s; }
static void connects(UIScene *s, UISceneConnectionOptions *o) { id to = s.delegate; if ([to respondsToSelector:@selector(scene:willConnectToSession:options:)]) [to scene:s willConnectToSession:s.session options:o]; }
static void posted(UIScene *s) { [NSNotificationCenter.defaultCenter post:UISceneWillConnectNotification from:s]; }
static int shown(UIWindowScene *s) { int n = 0; for (UIWindow *w in s.windows) if (!w.hidden) n++; return n; }
static UIWindow *over(UIWindowScene *s) { for (UIWindow *w in s.windows) if (!w.hidden && w.windowLevel > UIWindowLevelAlert) return w; return nil; }
static BOOL saw(BloodView *v, int what) { for (int i = 0; i < v->n; i++) if (v->said[i] == what) return YES; return NO; }
#define SAY(name) do { id to = s.delegate; if ([to respondsToSelector:@selector(name:)]) [to name:s]; } while (0)
// The life of a scene from here on, and everything in it goes to the delegate that the scene has.
static void lives(UIWindowScene *s, int links) {
    IS([(id)s.delegate isKindOfClass:Scene.class]);
    if (![(id)s.delegate isKindOfClass:Scene.class]) return;
    Scene *ours = (Scene *)s.delegate; UIWindow *w = ours.window;
    BOOL early = s.activationState == UISceneActivationStateForegroundInactive || s.activationState == UISceneActivationStateBackground;
    IS(w && !w.hidden && w.windowScene == s && [w.rootViewController isKindOfClass:Page.class] && shown(s) == 1 + early && !over(s) == !early);
    if (!w) return;
    Page *page = (Page *)w.rootViewController; BloodView *v = page.blood;
    IS(page->links == links && views == 1 && s.windows->n == 1 + early);
    SAY(sceneWillEnterForeground); s.activationState = UISceneActivationStateForegroundActive; SAY(sceneDidBecomeActive); later();
    IS(shown(s) == 1 && !over(s) && ours.window == w && w.rootViewController == page);
    // The app switcher: covered as soon as the app is not in front, and still in the background, where iOS takes its picture.
    s.activationState = UISceneActivationStateForegroundInactive; SAY(sceneWillResignActive);
    IS(over(s) && shown(s) == 2 && saw(v, Covers));
    later(); IS(over(s));
    s.activationState = UISceneActivationStateBackground; SAY(sceneDidEnterBackground);
    IS(over(s) && v.away && leftAt);
    [NSNotificationCenter.defaultCenter post:UIApplicationProtectedDataWillBecomeUnavailable from:nil];
    IS(saw(v, Away) && phoneLocked);
    later(); IS(over(s));
    v->n = 0; SAY(sceneWillEnterForeground);
    IS(saw(v, Foreground) && !v.away && !leftAt && !phoneLocked && over(s));
    s.activationState = UISceneActivationStateForegroundActive; SAY(sceneDidBecomeActive); later();
    IS(!over(s) && shown(s) == 1);
    id to = s.delegate; if ([to respondsToSelector:@selector(scene:openURLContexts:)]) [to scene:s openURLContexts:link()];
    IS(page->links == links + 1);
    if ([to respondsToSelector:@selector(scene:continueUserActivity:)]) [to scene:s continueUserActivity:[NSUserActivity new]];
    IS(page->codes == links + 1);
}
int main(void) {
    id app = [App new];
    if ([app respondsToSelector:@selector(application:willFinishLaunchingWithOptions:)]) IS([app application:UIApplication.sharedApplication willFinishLaunchingWithOptions:nil]);
    UISceneConnectionOptions *o = [UISceneConnectionOptions new]; o.URLContexts = link(); o.userActivities = [NSSet setWithObject:[NSUserActivity new]];
    UIWindowScene *s;
    way = "a session of our own"; s = scene_of(@"app"); s.delegate = [Scene new]; connects(s, o); posted(s); lives(s, 1);
    way = "a session of our own, the notification first"; s = scene_of(@"app"); s.delegate = [Scene new]; posted(s); connects(s, o); lives(s, 1);
    way = "a session of our own, its delegate set after the notification"; s = scene_of(@"app"); posted(s); s.delegate = [Scene new]; connects(s, o); lives(s, 1);
    way = "the same, and the link of the start comes to the page that is there"; s = scene_of(@"app"); posted(s); s.delegate = [Scene new]; connects(s, o); later(); lives(s, 1);
    way = "the same, taken over in the background"; s = scene_of(@"app"); s.activationState = UISceneActivationStateBackground; posted(s); s.delegate = [Scene new]; connects(s, o); lives(s, 1);
    way = "another's delegate set after the notification"; s = scene_of(@"app"); posted(s); s.delegate = (id)[Other new]; later(); lives(s, 0);
    way = "none set after the notification"; s = scene_of(@"app"); posted(s); s.delegate = nil; later(); lives(s, 0);
    way = "another's session, its delegate is not here"; s = scene_of(@"app"); connects(s, o); posted(s); lives(s, 0);
    way = "the same, and told twice"; s = scene_of(@"app"); posted(s); posted(s); lives(s, 0);
    way = "the same, and UIKit tells ours after it"; s = scene_of(@"app"); posted(s); connects(s, o); lives(s, 1);
    way = "another's session, its delegate is here and puts up a window"; s = scene_of(@"app"); Other *other = [Other new]; s.delegate = (id)other; connects(s, o); posted(s); lives(s, 0); IS(!other->told && !other->mine.windowScene && !other->mine.rootViewController->asked);
    way = "another's session, taken over in the background"; s = scene_of(@"app"); s.activationState = UISceneActivationStateBackground; posted(s); lives(s, 0);
    way = "another's session, taken over before it is active"; s = scene_of(@"app"); s.activationState = UISceneActivationStateForegroundInactive; posted(s); lives(s, 0);
    way = "a second scene of another's"; UIWindowScene *first = scene_of(@"app"); posted(first); NSSet *both = there; s = scene_of(@"app"); there = both; [both add:s]; posted(s); IS(!s.delegate && !shown(s)); lives(first, 0);
    way = "a scene that keeps its delegate"; s = scene_of(@"app"); deaf = YES; posted(s); deaf = NO; IS(!s.delegate && !s.windows->n);
    way = "a scene that is not the app's own"; s = scene_of(@"screen"); posted(s); IS(!s.delegate && !shown(s));
    way = "a scene without windows"; UIScene *bare = [UIScene new]; bare.session = [UISceneSession new]; bare.session.role = @"app"; posted(bare); IS(!bare.delegate);
    if (!bad) printf("window: 17 starts: one window and one view of the vault at most, and with it the cover and the lock\n");
    return bad != 0;
}
OBJC
tried() { # MAIN.M     0: it runs as it should
    { echo '#include "kit.h"'; cat "$d/kit.m"
      sed -n '/^@interface Scene : /,/^@implementation Scene /p' "$1" | sed '$d'; sed -n '/^static const char Owner;/p; /^@implementation Scene /,/^@end/p; /^static void adopt(/,/^}/p; /^@interface App : /,/^@end/p' "$1"
      sed -n '/^@implementation App/,/^@end/p' "$1"; cat "$d/run.m"; } > "$d/all.m"
    # GCC's runtime wants each variable of an object in its interface, and has neither weak references nor kinds of a set; nothing is ever freed here.
    sed -i 's/__weak //; s/^@property(nonatomic, strong)/@property(assign)/; s/NSSet<UIOpenURLContext \*>/NSSet/; s/NSSet<NSUserActivity \*>/NSSet/; s/^@interface Scene : UIResponder <UIWindowSceneDelegate>$/& { UIWindow *_window, *_cover; NSUInteger _turns, _task; }/; /^@implementation Scene {$/,/^}$/c\@implementation Scene\n@synthesize window = _window;' "$d/all.m"
    ${CLANG:-clang} -x objective-c -fobjc-runtime=gcc -fconstant-string-class=NSConstantString -fblocks -w -I"$(dirname "$(gcc -print-file-name=include/objc/objc.h)")/.." "$d/all.m" -o "$d/all" -l:libobjc.so.4 2> "$d/said" || { cat "$d/said" >&2; return 2; }
    timeout 20 "$d/all"
}
tried "$m"
[ -z "${M:-}" ] || exit 0
n=0
while IFS='~' read -r what how; do
    sed "$how" "$m" > "$d/broken.m"
    ! cmp -s "$m" "$d/broken.m" || { echo "window: breaks nothing: $what"; exit 1; }
    rc=0; tried "$d/broken.m" > "$d/out" 2>&1 || rc=$?
    case $rc in 0) echo "MISSED  $what"; exit 1 ;; 2) echo "DOES NOT BUILD  $what"; head -5 "$d/out"; exit 1 ;; esac
    n=$((n + 1))
done <<'BROKEN'
nobody listens for a scene~s/addObserverForName:UISceneWillConnectNotification/addObserverForName:UIApplicationProtectedDataWillBecomeUnavailable/
the scene keeps the other's delegate~/^    scene\.delegate = ours;$/d
ours is not told of the scene~/^    \[ours connect:(UIWindowScene \*)scene\];$/d
a second window~/^    if (self\.window) return;$/d
any scene is taken for the app's~s/ || !\[scene\.session\.role isEqualToString:UIWindowSceneSessionRoleApplication\]//
the other's window stays~/^    for (UIWindow \*other in /d
the other's window is hidden and kept~s/ other\.windowScene = nil;//
an ordinary start gets a second page~s/^    BOOL made = before\.window != nil;$/    BOOL made = NO;/
the cover is left with the one before~/^        _cover = before->_cover;$/d
a delegate that comes late is never seen~/^        dispatch_async(dispatch_get_main_queue(), ^{ adopt(scene); });$/d
a second scene gets a second view of the vault~/^        if (s != scene \&\& /s/return;/(void)0;/
a view without one who covers it~/^    if (scene\.delegate != ours) return;$/d
taken over out of sight, and not covered~/^    if (scene\.activationState == UISceneActivationStateForegroundInactive || /d
the link that started the app is lost~/receiveSetup:options\.URLContexts/d
a code that started the app is lost~/receiveActivities:options\.userActivities/d
a code that comes while the app runs is lost~/receiveActivities:\[NSSet setWithObject:activity\]/d
BROKEN
echo "window: $n broken copies, each seen"
