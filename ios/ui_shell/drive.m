// Works the app in the simulator by a script, for a machine with nobody at it: VB_SCRIPT is its lines, or a file's with VB_SCRIPT=@PATH.
//   press NAME    what VoiceOver would press: the first control of that name    type TEXT    by the keyboard's own way in    until NAME    two minutes at most
//   wait MS    picture    a picture is chosen    choose FILE    one that the app saved    tree    VoiceOver's names, on stderr, without their values: one may be a secret
//   leave    only phone_walk.blood does it: in the simulator somebody presses Home    #    nothing
// Each line is said on stderr as "drive: LINE: done" or ": NO". Only in the simulator's builds (build.sh), with test vaults.
#import "BloodView.h"
#import <UIKit/UIKit.h>
#include <stdio.h>

static void say(NSString *form, ...) {
    va_list all;
    va_start(all, form);
    fprintf(stderr, "%s\n", [[NSString alloc] initWithFormat:form arguments:all].UTF8String);
    va_end(all);
}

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

static void step(BloodView *view, NSArray<NSString *> *lines, NSUInteger at, int tries) {
    if (at >= lines.count) { say(@"drive: end"); return; }
    NSString *line = lines[at];
    NSRange gap = [line rangeOfString:@" "];
    NSString *what = gap.location == NSNotFound ? line : [line substringToIndex:gap.location];
    NSString *rest = gap.location == NSNotFound ? @"" : [line substringFromIndex:gap.location + 1];
    double wait = 0.4;
    BOOL done = YES, quiet = !line.length || [line hasPrefix:@"#"];
    if (quiet) {
        wait = 0;
    } else if ([what isEqualToString:@"press"]) {
        done = [named(view, rest, YES) accessibilityActivate];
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
    } else if ([what isEqualToString:@"picture"]) {
        [view post:3 bytes:nil];
    } else if ([what isEqualToString:@"choose"]) {
        [view post:4 bytes:[rest dataUsingEncoding:NSUTF8StringEncoding]];
    } else if ([what isEqualToString:@"tree"]) {
        for (UIAccessibilityElement *e in view.accessibilityElements) {
            CGRect r = e.accessibilityFrameInContainerSpace;
            say(@"drive:   %.0f %.0f %.0f %.0f \"%@\"%@", r.origin.x, r.origin.y, r.size.width, r.size.height, e.accessibilityLabel,
                  e.accessibilityTraits & UIAccessibilityTraitButton ? @" button" : @"");
        }
    } else {
        done = NO;
    }
    if (!quiet) say(@"drive: %@: %@", [what isEqualToString:@"type"] ? @"type" : line, done ? @"done" : @"NO");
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
