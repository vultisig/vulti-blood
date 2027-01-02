// Works the app in the simulator by a script, for a machine with nobody at it: VB_SCRIPT is its lines, or a file's with VB_SCRIPT=@PATH.
//   press NAME    what VoiceOver would press: the first control of that name    type TEXT    by the keyboard's own way in    until NAME    two minutes at most
//   touch X Y    a finger down and up there    scroll DY X Y    what is under X Y moves by DY    back    the left edge's swipe, its end
//   size W H    the view's room, changed while it runs (0 0: the window's again)
//   link URL    as the Camera app opens the app at a code of Vulti's
//   shot NAME    run.sh takes the screen's picture    out NAME    run.sh sends the app to the background and brings it back
//   wait MS    picture    a picture is chosen    choose FILE    one that the app saved    tree    VoiceOver's names, on stderr, without their values: one may be a secret
//   time ROW / LINE / NAME    LINE is one of the above; how long until NAME is there, looked for at each picture of the screen, and the longest time between two
//       pictures from the press until a second after NAME came: "drive: time ROW: MS, stood still MS" (time.sh)
//   leave    only phone_walk.blood does it: in the simulator `out` does what Home does    #    nothing
// Each line is said on stderr as "drive: LINE: done" or ": NO". Only in the simulator's builds (build.sh), with test vaults.
#import "BloodView.h"
#import <QuartzCore/CAMetalLayer.h>
#import <UIKit/UIKit.h>
#include <stdio.h>

static void say(NSString *form, ...) {
    va_list all;
    va_start(all, form);
    fprintf(stderr, "%s\n", [[NSString alloc] initWithFormat:form arguments:all].UTF8String);
    va_end(all);
}

@interface BloodView (Drive)
- (void)point:(uint32_t)kind at:(CGPoint)p;     // BloodView.m has them: where a finger's place and a key go on to Blood
- (void)press:(int32_t)key mods:(uint32_t)mods;
@end

@interface UIAccessibilityElement (Drive)
- (BOOL)accessibilityActivates;     // BloodView's elements have it
@end

static UIAccessibilityElement *named(BloodView *view, NSString *name, BOOL control) {
    for (UIAccessibilityElement *e in view.accessibilityElements) {
        // A heading and a text of the same name are not pressed.
        if ([e.accessibilityLabel isEqualToString:name] && (!control || [e accessibilityActivates])) return e;
    }
    return nil;
}

static void step(BloodView *view, NSArray<NSString *> *lines, NSUInteger at, int tries);

// One row of time.sh: the screen's own clock calls it for each picture.
@interface DriveClock : NSObject
@end
@implementation DriveClock {
    BloodView *_view; NSArray<NSString *> *_lines; NSUInteger _at; NSString *_row, *_name;
    CFTimeInterval _from, _last, _there, _gap; CADisplayLink *_link;
}
- (void)row:(NSString *)row name:(NSString *)name view:(BloodView *)view lines:(NSArray<NSString *> *)lines at:(NSUInteger)at from:(CFTimeInterval)from {
    _row = row; _name = name; _view = view; _lines = lines; _at = at; _from = _last = from;
    _link = [CADisplayLink displayLinkWithTarget:self selector:@selector(picture:)];
    [_link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}
- (void)picture:(CADisplayLink *)link {
    (void)link;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - _last > _gap) _gap = now - _last;
    _last = now;
    if (!_there && named(_view, _name, NO)) _there = CACurrentMediaTime();
    BOOL late = !_there && now - _from > 120;
    if (!late && (!_there || now - _there < 1)) return;
    [_link invalidate];
    if (late) { say(@"drive: time %@: NO", _row); say(@"drive: end"); return; }
    say(@"drive: time %@: %.1f, stood still %.1f", _row, (_there - _from) * 1000, _gap * 1000);
    step(_view, _lines, _at + 1, 0);
}
@end

static void step(BloodView *view, NSArray<NSString *> *lines, NSUInteger at, int tries) {
    if (at >= lines.count) { say(@"drive: end"); return; }
    NSString *line = lines[at];
    NSRange gap = [line rangeOfString:@" "];
    NSString *what = gap.location == NSNotFound ? line : [line substringToIndex:gap.location];
    NSString *rest = gap.location == NSNotFound ? @"" : [line substringFromIndex:gap.location + 1];
    double wait = 0.4;
    BOOL done = YES, quiet = !line.length || [line hasPrefix:@"#"];
    static CFTimeInterval began; static NSString *row, *wanted;
    if (!quiet && [what isEqualToString:@"time"]) {
        NSArray<NSString *> *of = [rest componentsSeparatedByString:@" / "];
        if (of.count != 3) { say(@"drive: %@: NO", line); say(@"drive: end"); return; }
        row = of[0]; wanted = of[2]; line = of[1];
        gap = [line rangeOfString:@" "];
        what = gap.location == NSNotFound ? line : [line substringToIndex:gap.location];
        rest = gap.location == NSNotFound ? @"" : [line substringFromIndex:gap.location + 1];
        began = CACurrentMediaTime();
    }
    if (quiet) {
        wait = 0;
    } else if ([what isEqualToString:@"press"]) {
        done = [named(view, rest, YES) accessibilityActivate];
        // Not there yet: a person waits a moment too (a fresh install's first sheet comes after the first second). Five seconds at most.
        if (!done && tries < 25) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(NSEC_PER_SEC / 5)), dispatch_get_main_queue(), ^{ step(view, lines, at, tries + 1); });
            return;
        }
    } else if ([what isEqualToString:@"type"]) {
        done = view.isFirstResponder;
        // A letter at a time, as fingers do.
        for (NSUInteger i = 0; done && i < rest.length; ) {
            NSRange one = [rest rangeOfComposedCharacterSequenceAtIndex:i];
            [view insertText:[rest substringWithRange:one]];
            i = NSMaxRange(one);
        }
    } else if ([what isEqualToString:@"until"]) {
        done = named(view, rest, NO) != nil;
        if (!done && tries < 600) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(NSEC_PER_SEC / 5)), dispatch_get_main_queue(), ^{ step(view, lines, at, tries + 1); });
            return;
        }
    } else if ([what isEqualToString:@"wait"]) {
        wait = rest.doubleValue / 1000.0;
    } else if ([what isEqualToString:@"shot"]) {
        // run.sh reads the line below and takes the screen's picture under that name.
        wait = 1.2;
    } else if ([what isEqualToString:@"out"]) {
        // run.sh brings another app to the front and ours back: the app is in the background meanwhile, as when Home is pressed.
        wait = 6;
    } else if ([what isEqualToString:@"picture"]) {
        [view post:3 bytes:nil];
    } else if ([what isEqualToString:@"choose"]) {
        [view post:4 bytes:[rest dataUsingEncoding:NSUTF8StringEncoding]];
    } else if ([what isEqualToString:@"link"]) {
        // As iOS tells the scene of a page's address that the Camera app opened the app at. That iOS does so at all needs the released name and the site's file.
        NSUserActivity *a = [[NSUserActivity alloc] initWithActivityType:NSUserActivityTypeBrowsingWeb];
        a.webpageURL = [NSURL URLWithString:rest];
        UIScene *scene = view.window.windowScene;
        done = scene.delegate != nil;
        if (done) [scene.delegate scene:scene continueUserActivity:a];
    } else if ([what isEqualToString:@"touch"]) {
        // A finger down and up at a place, from where BloodView hands it to Blood: UIKit's own way to the view is not walked.
        NSArray<NSString *> *xy = [rest componentsSeparatedByString:@" "];
        done = xy.count == 2;
        if (done) {
            CGPoint p = CGPointMake(xy[0].doubleValue, xy[1].doubleValue);
            [view point:4 at:p];
            [view point:5 at:p];
        }
    } else if ([what isEqualToString:@"scroll"]) {
        // The hidden scroller is moved as a fling's end would move it, and BloodView reads it.
        UIScrollView *under = nil;
        for (UIView *v in view.subviews) if ([v isKindOfClass:UIScrollView.class]) under = (UIScrollView *)v;
        NSArray<NSString *> *of = [rest componentsSeparatedByString:@" "];
        done = under != nil && of.count == 3;
        // Where the finger is: what is under it moves.
        if (done) [view point:3 at:CGPointMake(of[1].doubleValue, of[2].doubleValue)];
        CGPoint at = under.contentOffset;
        if (done) [under setContentOffset:CGPointMake(at.x, at.y + of[0].doubleValue) animated:YES];
        wait = 0.8;
    } else if ([what isEqualToString:@"back"]) {
        // What the swipe from the left edge sends when it has gone far enough.
        [view press:27 mods:0];
    } else if ([what isEqualToString:@"size"]) {
        // The room changes while the app runs, as when a phone folds open: the view's own frame in its window. "size 0 0": the window's again.
        NSArray<NSString *> *wh = [rest componentsSeparatedByString:@" "];
        CGRect all = view.window.bounds;
        double w = wh.count == 2 ? wh[0].doubleValue : 0, h = wh.count == 2 ? wh[1].doubleValue : 0;
        view.frame = w > 0 && h > 0 ? CGRectMake(0, 0, w, h) : all;
        say(@"drive:   the view is %.0f by %.0f", view.bounds.size.width, view.bounds.size.height);
    } else if ([what isEqualToString:@"tree"]) {
        UIEdgeInsets in = view.safeAreaInsets;
        say(@"drive:   room %.0f by %.0f in a window of %.0f by %.0f, at %.0fx; inside %.0f %.0f %.0f %.0f (left top right bottom)", view.bounds.size.width, view.bounds.size.height,
            view.window.bounds.size.width, view.window.bounds.size.height, view.traitCollection.displayScale, in.left, in.top, in.right, in.bottom);
        for (UIAccessibilityElement *e in view.accessibilityElements) {
            CGRect r = e.accessibilityFrameInContainerSpace;
            say(@"drive:   %.0f %.0f %.0f %.0f \"%@\"%@", r.origin.x, r.origin.y, r.size.width, r.size.height, e.accessibilityLabel,
                  e.accessibilityTraits & UIAccessibilityTraitButton ? @" button" : @"");
        }
    } else {
        done = NO;
    }
    if (!quiet) say(@"drive: %@: %@", [what isEqualToString:@"type"] ? @"type" : line, done ? @"done" : @"NO");
    if (done && row) {
        NSString *of = row; row = nil;
        [[DriveClock new] row:of name:wanted view:view lines:lines at:at from:began];
        return;
    }
    row = nil;
    // What follows would be another screen's.
    if (!done) { say(@"drive: end"); return; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(wait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ step(view, lines, at + 1, 0); });
}

void vb_drive(BloodView *view) {
    NSString *script = NSProcessInfo.processInfo.environment[@"VB_SCRIPT"];
    if ([script hasPrefix:@"@"]) script = [NSString stringWithContentsOfFile:[script substringFromIndex:1] encoding:NSUTF8StringEncoding error:NULL];
    if (!script.length) return;
    NSArray<NSString *> *lines = [script componentsSeparatedByString:@"\n"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ step(view, lines, 0, 0); });
}
