// The iPhone app's frame: one scene, one BloodView, what covers it in the app switcher, and what wakes it. Everything a person sees is
// Blood's (entry.blood). EXPERIMENT, for test vaults alone.
#import "BloodView.h"
#import <AuthenticationServices/AuthenticationServices.h>
#import "../../mac/ui-shell/keys/TestGroup.h"
#import "BloodApp.h"
#include <stdlib.h>
void ui_metal_begin_early(void);     // pkg/ui/mac/ui_abi.h
#ifdef VB_DRIVE
void vb_drive(BloodView *view);     // drive.m: works the app by a script, in the simulator's builds alone
#endif

// entry.blood's numbers for BloodView.post.
enum { Dark = 1, Light = 2, Foreground = 5, CameraLeft = 6, CameraRight = 7, SetupLink = 8, PinchBegin = 9, PinchMove = 10, PinchEnd = 11, Transparency = 12, FindList = 13, PhotoLeft = 14, PhotoRight = 15 };

static NSString *const Name = @"Vulti Blood Screens";     // blood/ui_app/core/own_name.blood; build.sh refuses another

// Match app.look.ink().surface under UIKit glass, including appearance changes.
@interface VultiBarSurface : UIView
@end
@implementation VultiBarSurface
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
            unsigned hex = tc.userInterfaceStyle == UIUserInterfaceStyleDark ? 0x120809 : 0xFEF5F6;
            return [UIColor colorWithRed:(hex >> 16) / 255.0 green:((hex >> 8) & 255) / 255.0 blue:(hex & 255) / 255.0 alpha:1];
        }];
    }
    return self;
}
@end

// The preview is above Metal. Place the two scanner controls above it too,
// and keep their actions in Blood so every scan flow uses the same cleanup.
#import <objc/runtime.h>
@interface CALayer (VultiLiveScan)
- (void)vbScannerMode:(NSInteger)mode;
@end
@implementation CALayer (VultiLiveScan)
- (void)vbScannerMode:(NSInteger)mode {
    UIView *controls = objc_getAssociatedObject(self, @selector(vbScannerMode:));
    if (!mode) {
        [controls removeFromSuperview];
        objc_setAssociatedObject(self, @selector(vbScannerMode:), nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (![self.superlayer.delegate isKindOfClass:BloodView.class]) return;
    BloodView *view = (BloodView *)self.superlayer.delegate;
    self.mask = nil;
    self.cornerRadius = 0;
    self.frame = view.bounds;
    if (controls && controls.tag == mode) { controls.frame = view.bounds; return; }
    [controls removeFromSuperview];
    controls = [[UIView alloc] initWithFrame:view.bounds];
    controls.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    controls.tag = mode;
    controls.accessibilityViewIsModal = YES;
    [view addSubview:controls];
    objc_setAssociatedObject(self, @selector(vbScannerMode:), controls, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak BloodView *weakView = view;
    for (NSInteger i=0; i<(mode==2 ? 1 : 2); ++i) {
        UIButtonConfiguration *style = UIButtonConfiguration.filledButtonConfiguration;
        style.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
        style.baseBackgroundColor = [UIColor colorWithWhite:0 alpha:0.62];
        style.baseForegroundColor = UIColor.whiteColor;
        style.image = [UIImage systemImageNamed:i ? @"photo" : (mode==3 ? @"checkmark" : @"xmark")];
        NSString *label = i ? NSLocalizedString(@"Choose image",nil) : (mode==3 ? NSLocalizedString(@"Done",nil) : NSLocalizedString(@"Cancel",nil));
        UIButton *button = [UIButton buttonWithConfiguration:style primaryAction:[UIAction actionWithHandler:^(__kindof UIAction *a) {
            (void)a;
            [weakView post:i ? CameraRight : CameraLeft bytes:nil];
        }]];
        button.accessibilityLabel = label;
        button.translatesAutoresizingMaskIntoConstraints = NO;
        [controls addSubview:button];
        UILayoutGuide *safe = controls.safeAreaLayoutGuide;
        [NSLayoutConstraint activateConstraints:@[
            [button.widthAnchor constraintEqualToConstant:48],
            [button.heightAnchor constraintEqualToConstant:48],
            i ? [button.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-18] : [button.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:18],
            i ? [button.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-16] : [button.topAnchor constraintEqualToAnchor:safe.topAnchor constant:12]
        ]];
    }
}
@end

@interface VBWelcomeMark : UIView
@end
@implementation VBWelcomeMark {
    NSArray<UIView *> *_planets;
    BOOL _paused;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.userInteractionEnabled = NO;
    self.accessibilityElementsHidden = YES;
    NSMutableArray *planets = [NSMutableArray array];
    for (NSString *symbol in @[@"key.fill", @"lock.fill", @"number", @"faceid", @"creditcard.fill", @"doc.fill", @"person.2.fill"]) {
        UIView *disc = [UIView new];
        disc.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
        UIImageView *glyph = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol]];
        glyph.contentMode = UIViewContentModeScaleAspectFit;
        [disc addSubview:glyph];
        [self addSubview:disc];
        [planets addObject:disc];
    }
    _planets = planets;
    NSNotificationCenter *events = NSNotificationCenter.defaultCenter;
    for (NSString *event in @[UIAccessibilityReduceMotionStatusDidChangeNotification,
                               UIApplicationDidBecomeActiveNotification, UIApplicationWillResignActiveNotification]) {
        [events addObserver:self selector:@selector(motionChanged:) name:event object:nil];
    }
    return self;
}

- (void)motionChanged:(NSNotification *)note {
    _paused = [note.name isEqualToString:UIApplicationWillResignActiveNotification] ||
              UIApplication.sharedApplication.applicationState != UIApplicationStateActive;
    [self setNeedsLayout];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window) {
        for (UIView *disc in _planets) [disc.layer removeAnimationForKey:@"orbit"];
    } else {
        _paused = UIApplication.sharedApplication.applicationState != UIApplicationStateActive;
        [self setNeedsLayout];
    }
}

// Move only the centers. Core Animation keeps the glyphs upright without
// redrawing the grid or the shield on every display refresh.
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat k = MIN(self.bounds.size.width / 320, self.bounds.size.height / 270);
    CGPoint center = CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds));
    CGFloat offsets[] = {-0.52, 1.5744, 3.6688, 3.44, 5.0108, 0.2984, 1.8692};
    for (NSUInteger i = 0; i < _planets.count; ++i) {
        UIView *disc = _planets[i];
        CGFloat radius = k * (i < 3 ? 82 : 117), r = k * (i < 3 ? 15 : 16);
        CGFloat angle = offsets[i];
        disc.bounds = CGRectMake(0, 0, 2*r, 2*r);
        disc.layer.cornerRadius = r;
        disc.layer.shadowColor = self.tintColor.CGColor;
        disc.layer.shadowOpacity = 0.12;
        disc.layer.shadowRadius = 5*k;
        disc.layer.shadowOffset = CGSizeMake(0, 2*k);
        disc.subviews.firstObject.frame = CGRectInset(disc.bounds, r - 7.5*k, r - 7.5*k);
        disc.center = CGPointMake(center.x + radius*cos(angle), center.y + radius*sin(angle));
        [disc.layer removeAnimationForKey:@"orbit"];
        if (_paused || !self.window || UIAccessibilityIsReduceMotionEnabled() || k <= 0) continue;
        BOOL clockwise = i < 3;
        UIBezierPath *path = [UIBezierPath bezierPathWithArcCenter:center radius:radius startAngle:angle
            endAngle:angle + (clockwise ? 2 : -2)*M_PI clockwise:clockwise];
        CAKeyframeAnimation *orbit = [CAKeyframeAnimation animationWithKeyPath:@"position"];
        orbit.path = path.CGPath;
        orbit.calculationMode = kCAAnimationPaced;
        orbit.duration = clockwise ? 24 : 40;
        orbit.repeatCount = HUGE_VALF;
        orbit.beginTime = 1;
        [disc.layer addAnimation:orbit forKey:@"orbit"];
    }
}
- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    UIColor *red = self.tintColor;
    CGFloat k = MIN(self.bounds.size.width / 320, self.bounds.size.height / 270);
    CGContextTranslateCTM(ctx, CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds));
    CGContextScaleCTM(ctx, k, k);
    for (NSInteger i=-4; i<=4; i++) {
        [[red colorWithAlphaComponent:0.047 - fabs((double)i)*0.010] setStroke];
        UIBezierPath *line = UIBezierPath.bezierPath;
        [line moveToPoint:CGPointMake(i*36,-126)]; [line addLineToPoint:CGPointMake(i*36,126)];
        [line moveToPoint:CGPointMake(-148,i*36)]; [line addLineToPoint:CGPointMake(148,i*36)];
        line.lineWidth = 0.65; [line stroke];
    }
    CGFloat radii[] = {82, 100, 117};
    for (int i=0;i<3;i++) {
        CGFloat r = radii[i];
        [[red colorWithAlphaComponent:0.12-i*0.03] setStroke];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(-r,-r,2*r,2*r)] stroke];
    }
    CGContextSaveGState(ctx);
    CGContextSetShadowWithColor(ctx,CGSizeMake(0,9),19,[red colorWithAlphaComponent:0.16].CGColor);
    [UIColor.secondarySystemGroupedBackgroundColor setFill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(-56,-56,112,112)] fill];
    CGContextRestoreGState(ctx);
    CGContextScaleCTM(ctx,0.78,0.78);
    CGContextTranslateCTM(ctx,-50,-50);
    UIBezierPath *shield = UIBezierPath.bezierPath;
    [shield moveToPoint:CGPointMake(50,7)]; [shield addLineToPoint:CGPointMake(86,20)]; [shield addLineToPoint:CGPointMake(86,46)];
    [shield addCurveToPoint:CGPointMake(50,94) controlPoint1:CGPointMake(86,69) controlPoint2:CGPointMake(70,86)];
    [shield addCurveToPoint:CGPointMake(14,46) controlPoint1:CGPointMake(30,86) controlPoint2:CGPointMake(14,69)];
    [shield addLineToPoint:CGPointMake(14,20)]; [shield closePath];
    [red setFill]; [shield fill];
    [UIColor.secondarySystemGroupedBackgroundColor setFill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(41,37,18,18)] fill];
    UIBezierPath *slot = UIBezierPath.bezierPath;
    [slot moveToPoint:CGPointMake(46,52)]; [slot addLineToPoint:CGPointMake(43,70)];
    [slot addLineToPoint:CGPointMake(57,70)]; [slot addLineToPoint:CGPointMake(54,52)]; [slot closePath]; [slot fill];
}
@end

#if !TARGET_OS_SIMULATOR
static NSString *VBReadyFolder(NSString *home) {
    NSString *dest = VBUpgradeGroup(home);
    if (!dest.length) return nil;
    NSData *a = [home dataUsingEncoding:NSUTF8StringEncoding], *g = [dest dataUsingEncoding:NSUTF8StringEncoding];
    return vulti_ios_storage_ready(a.bytes, a.length, g.bytes, g.length) ? dest : nil;
}
#endif

@interface Page : UIViewController <UIGestureRecognizerDelegate>
@property(nonatomic, readonly) BloodView *blood;
@end

@implementation Page {
    dispatch_source_t _bell;
    dispatch_block_t _refresh;
    NSMutableData *_setup;
}
- (void)deliverSetup {
    if (!_blood.handle || !_setup || _blood.away) return;
    NSMutableData *data = _setup;
    _setup = nil;
    [_blood post:SetupLink bytes:data];
    [data resetBytesInRange:NSMakeRange(0, data.length)];
}
- (void)receiveSetup:(NSSet<UIOpenURLContext *> *)contexts {
    for (UIOpenURLContext *ctx in contexts) {
        NSURL *url = ctx.URL;
        if (![url.scheme.lowercaseString isEqualToString:@"otpauth"]) continue;
        NSString *link = url.absoluteString;
        NSUInteger count = [link lengthOfBytesUsingEncoding:NSUTF8StringEncoding];
        if (!count || count > 8192) continue;
        [_setup resetBytesInRange:NSMakeRange(0, _setup.length)];
        _setup = [NSMutableData dataWithLength:count];
        [link getBytes:_setup.mutableBytes maxLength:count usedLength:NULL encoding:NSUTF8StringEncoding options:0 range:NSMakeRange(0,link.length) remainingRange:NULL];
        [self deliverSetup];
        break;
    }
}
- (void)welcome:(NSString *)home {
    UIView *root = [UIView new];
    root.backgroundColor = UIColor.systemBackgroundColor;
    self.view = root;
    UIScrollView *scroll = [UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:scroll];
    UIStackView *stack = [UIStackView new];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 10;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:stack];
    UILayoutGuide *safe = root.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:16],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-18],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:28],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-28],
        [stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-56]
    ]];
    UIColor *red = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc){
        return tc.userInterfaceStyle == UIUserInterfaceStyleDark ? [UIColor colorWithRed:1 green:0.29 blue:0.33 alpha:1] : [UIColor colorWithRed:0.73 green:0.055 blue:0.15 alpha:1];
    }];
    root.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc){
        return tc.userInterfaceStyle == UIUserInterfaceStyleDark ? [UIColor colorWithRed:0.07 green:0.03 blue:0.04 alpha:1] : [UIColor colorWithRed:1 green:0.989 blue:0.989 alpha:1];
    }];
    UIView *top = [UIView new], *bottom = [UIView new];
    [stack addArrangedSubview:top];
    VBWelcomeMark *mark = [VBWelcomeMark new];
    mark.backgroundColor = UIColor.clearColor;
    mark.contentMode = UIViewContentModeRedraw;
    mark.tintColor = red;
    [stack addArrangedSubview:mark];
    [mark.heightAnchor constraintEqualToConstant:UIScreen.mainScreen.bounds.size.height < 720 ? 204 : 264].active = YES;
    UILabel *(^label)(NSString *,UIFontTextStyle) = ^UILabel *(NSString *copy,UIFontTextStyle style){
        UILabel *l = [UILabel new]; l.text = copy; l.textAlignment = NSTextAlignmentCenter; l.numberOfLines = 0;
        l.font = [UIFont preferredFontForTextStyle:style]; l.adjustsFontForContentSizeCategory = YES;
        [stack addArrangedSubview:l]; return l;
    };
    UILabel *heading = label(@"Welcome to Vulti",UIFontTextStyleLargeTitle);
    heading.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleLargeTitle] scaledFontForFont:[UIFont systemFontOfSize:33 weight:UIFontWeightBold]];
    heading.accessibilityTraits = UIAccessibilityTraitHeader;
    UILabel *sub = label(@"Your passwords, passkeys and codes.\nProtected across your devices.",UIFontTextStyleBody);
    sub.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleBody] scaledFontForFont:[UIFont systemFontOfSize:18]];
    sub.textColor = UIColor.secondaryLabelColor;
    [stack addArrangedSubview:bottom];
    [top.heightAnchor constraintEqualToAnchor:bottom.heightAnchor].active = YES;
    [top.heightAnchor constraintGreaterThanOrEqualToConstant:4].active = YES;
    [stack.heightAnchor constraintGreaterThanOrEqualToAnchor:scroll.frameLayoutGuide.heightAnchor constant:-34].active = YES;
    UILabel *status = label(@"Checking AutoFill…",UIFontTextStyleSubheadline);
    status.textColor = UIColor.secondaryLabelColor;
    status.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleSubheadline] scaledFontForFont:[UIFont systemFontOfSize:16]];
    __block BOOL asked = NO;
    __weak Page *weakPage = self;
    UIButton *fill = [UIButton buttonWithType:UIButtonTypeSystem];
    UIButtonConfiguration *plain = UIButtonConfiguration.plainButtonConfiguration;
    plain.image = [UIImage systemImageNamed:@"key.fill"]; plain.imagePadding = 7;
    plain.preferredSymbolConfigurationForImage = [UIImageSymbolConfiguration configurationWithPointSize:18];
    plain.contentInsets = NSDirectionalEdgeInsetsMake(12, 8, 12, 8); fill.configuration = plain;
    fill.tintColor = red; fill.hidden = YES;
    [stack addArrangedSubview:fill];
    __weak UIButton *weakFill = fill;
    __weak UILabel *weakStatus = status;
    _refresh = ^{
        if (![NSFileManager.defaultManager fileExistsAtPath:[NSBundle.mainBundle.builtInPlugInsPath stringByAppendingPathComponent:@"VultiAutoFill.appex"]]) {
            weakStatus.text = @"AutoFill unavailable";
            return;
        }
        [ASCredentialIdentityStore.sharedStore getCredentialIdentityStoreStateWithCompletion:^(ASCredentialIdentityStoreState *state) {
            dispatch_async(dispatch_get_main_queue(), ^{
                weakStatus.text = @"✓  AutoFill is on"; weakStatus.hidden = !state.enabled;
                weakFill.hidden = state.enabled;
                [weakFill setTitle:asked ? @"Open AutoFill Settings" : @"Enable AutoFill" forState:UIControlStateNormal];
            });
        }];
    };
    [fill addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){
        if (@available(iOS 18,*)) {
            if (!asked) {
                asked = YES;
                [ASSettingsHelper requestToTurnOnCredentialProviderExtensionWithCompletionHandler:^(BOOL enabled) {
                    dispatch_async(dispatch_get_main_queue(), ^{ [weakPage refresh]; });
                }];
                return;
            }
        }
        [ASSettingsHelper openCredentialProviderAppSettingsWithCompletionHandler:nil];
    }] forControlEvents:UIControlEventTouchUpInside];
    [self refresh];
    UILabel *note = label(@"",UIFontTextStyleFootnote); note.hidden = YES;
    note.textColor = UIColor.secondaryLabelColor;
#if !TARGET_OS_SIMULATOR
    if ([NSUserDefaults.standardUserDefaults boolForKey:@"AccessWelcome32"]) {
        note.hidden = NO; note.textColor = UIColor.systemRedColor;
        note.text = @"Vault unavailable. Unlock and try again.";
    }
#endif
    UIButtonConfiguration *config = UIButtonConfiguration.filledButtonConfiguration;
    config.titleTextAttributesTransformer = ^NSDictionary *(NSDictionary *attributes) {
        NSMutableDictionary *a = attributes.mutableCopy;
        a[NSFontAttributeName] = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleHeadline] scaledFontForFont:[UIFont systemFontOfSize:18 weight:UIFontWeightSemibold]];
        return a;
    };
    config.title = @"Continue"; config.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    config.buttonSize = UIButtonConfigurationSizeLarge; config.baseBackgroundColor = red;
    UIButton *next = [UIButton buttonWithConfiguration:config primaryAction:[UIAction actionWithHandler:^(__kindof UIAction *a) {
        Page *page = weakPage;
        if (!page) return;
#if !TARGET_OS_SIMULATOR
        if (!VBReadyFolder(home)) {
            note.hidden = NO; note.textColor = UIColor.systemRedColor;
            note.text = @"Vault unavailable. Unlock and try again.";
            return;
        }
#endif
        [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"AccessWelcome32"];
        page->_refresh = nil;
        // The camera presenter resolves the window's root BloodView.
        // Give the vault a fresh controller even on the first run.
        Page *vault = [Page new];
        vault->_setup = page->_setup;
        page->_setup = nil;
        page.view.window.rootViewController = vault;
    }]];
    [stack addArrangedSubview:next];
    [next.heightAnchor constraintGreaterThanOrEqualToConstant:52].active = YES;
    label([NSString stringWithFormat:@"Lab  ·  %@ (%@)",NSBundle.mainBundle.infoDictionary[@"CFBundleShortVersionString"],NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"]],UIFontTextStyleCaption2).textColor = UIColor.secondaryLabelColor;
}
- (void)refresh { if (_refresh) _refresh(); }
- (void)loadView { [self openVault]; }
- (void)openVault {

    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
#if TARGET_OS_SIMULATOR
    NSString *storage = @"test";
#else
    NSString *storage = @"enclave";
#endif
    NSString *home = [NSString stringWithFormat:@"%@/Library/Application Support/%@/%@", NSHomeDirectory(), Name, storage];
    NSDictionary *info = NSBundle.mainBundle.infoDictionary;
    NSString *mode = @"";
#if !TARGET_OS_SIMULATOR
    BOOL welcomed = [NSUserDefaults.standardUserDefaults boolForKey:@"AccessWelcome32"];
    NSString *dest = welcomed ? VBReadyFolder(home) : nil;
    if (!dest) {
        [self welcome:home]; return;
    }
    mode = [@"\n" stringByAppendingString:dest];
#else
    if (!getenv("VB_SCRIPT") && ![NSUserDefaults.standardUserDefaults boolForKey:@"AccessWelcome32"]) {
        [self welcome:home]; return;
    }
#endif
#ifdef VB_DRIVE
    if (getenv("VB_SCRIPT")) mode = @"\nscript";
#endif
    NSString *begun = [NSString stringWithFormat:@"%@\n%@\n%@\n%@\n%@ (%@)%@", home, NSBundle.mainBundle.resourcePath,
                       NSLocale.preferredLanguages.firstObject ?: @"en", dark ? @"dark" : @"light",
                       info[@"CFBundleShortVersionString"] ?: @"?", info[@"CFBundleVersion"] ?: @"?", mode];
    BloodView *view = [[BloodView alloc] initWithState:[begun dataUsingEncoding:NSUTF8StringEncoding]];
    _blood = view;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(transparencyChanged:)
        name:UIAccessibilityReduceTransparencyStatusDidChangeNotification object:nil];
    if (self.isViewLoaded) {
        UIView *root = self.view;
        for (UIView *old in root.subviews) [old removeFromSuperview];
        view.frame = root.bounds;
        view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [root addSubview:view];
    } else { self.view = view; }
    UIPinchGestureRecognizer *pinch = [[UIPinchGestureRecognizer alloc] initWithTarget:self action:@selector(pinch:)];
    pinch.delegate = self;
    [view addGestureRecognizer:pinch];
    view.failed = ^(NSString *why) { NSLog(@"Vulti Blood: %@", why); };
    __weak Page *page = self;
    view.opened = ^(uint64_t handle) { [page listen:vulti_ios_bell(handle)]; dispatch_async(dispatch_get_main_queue(), ^{ [page deliverSetup]; }); };
    [self registerForTraitChanges:@[ UITraitUserInterfaceStyle.class ] withHandler:^(id<UITraitEnvironment> now, UITraitCollection *was) {
        (void)was;
        [page.blood post:now.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark ? Dark : Light bytes:nil];
    }];
}

// Keep the responder chain's existing commands. UIKit can validate one
// before the scene resigns active or a text field takes focus.
- (NSArray<UIKeyCommand *> *)keyCommands {
    NSArray<UIKeyCommand *> *other = [super keyCommands];
    if (_blood.isFirstResponder || self.presentedViewController) return other;
    UIKeyCommand *find = [UIKeyCommand keyCommandWithInput:@"f" modifierFlags:UIKeyModifierCommand action:@selector(findInList:)];
    return other ? [other arrayByAddingObject:find] : @[find];
}
- (BOOL)canUseShortcut {
#ifdef VB_DRIVE
    if (getenv("VB_SCRIPT")) return NO;
#endif
    UIWindow *window = _blood.window;
    return window.isKeyWindow && !window.hidden && window.windowScene &&
        window.windowScene.activationState == UISceneActivationStateForegroundActive &&
        !self.view.hidden && !_blood.hidden && !_blood.away && !_blood.isFirstResponder && !self.presentedViewController &&
        _blood.handle;
}
- (BOOL)canFindInList {
    return [self canUseShortcut] && vulti_ios_can_find(_blood.handle);
}
- (BOOL)canPerformAction:(SEL)action withSender:(id)sender {
    if (action == @selector(findInList:)) return [self canFindInList];
    return [super canPerformAction:action withSender:sender];
}
- (void)findInList:(UIKeyCommand *)sender {
    (void)sender;
    if ([self canFindInList]) [_blood post:FindList bytes:nil];
}

- (void)pressesBegan:(NSSet<UIPress *> *)presses withEvent:(UIPressesEvent *)event {
    UIKey *key = presses.count == 1 ? presses.anyObject.key : nil;
    BOOL right = key.keyCode == UIKeyboardHIDUsageKeyboardRightArrow;
    if ((right || key.keyCode == UIKeyboardHIDUsageKeyboardLeftArrow) && !key.modifierFlags &&
        [self canUseShortcut] && vulti_ios_can_step_photo(_blood.handle, right)) {
        [_blood post:right ? PhotoRight : PhotoLeft bytes:nil];
        return;
    }
    [super pressesBegan:presses withEvent:event];
}

// Defer delivery until after any in-flight frame. A covered view
// already rebuilds on return. Blood reads the current setting at draw time.
- (void)transparencyChanged:(NSNotification *)note {
    (void)note;
    __weak Page *page = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        BloodView *view = page.blood;
        if (view.handle && !view.away) [view post:Transparency bytes:nil];
    });
}

// Keep UIKit's normal scroll and edge gestures everywhere except over
// a visible gallery image. Blood performs the same hit check on begin.
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gesture {
    if (_blood.away || !_blood.handle) return NO;
    CGPoint p = [gesture locationInView:_blood];
    return vulti_ios_gallery_hit(_blood.handle, (float)p.x, (float)p.y);
}

- (void)pinch:(UIPinchGestureRecognizer *)gesture {
    if (_blood.away) return;
    if (gesture.state == UIGestureRecognizerStateBegan || gesture.state == UIGestureRecognizerStateChanged) {
        CGPoint p = [gesture locationInView:_blood];
        const float sample[] = {(float)gesture.scale, (float)p.x, (float)p.y};
        [_blood post:gesture.state == UIGestureRecognizerStateBegan ? PinchBegin : PinchMove
               bytes:[NSData dataWithBytes:sample length:sizeof sample]];
    } else {
        [_blood post:PinchEnd bytes:nil];
    }
}

// A job that is done, or another thread, writes a byte: the next frame looks. Blood reads it (Bell.quiet).
- (void)listen:(int)fd {
    if (fd < 0) return;
    __weak Page *page = self;
    _bell = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, (uintptr_t)fd, 0, dispatch_get_main_queue());
    dispatch_source_set_event_handler(_bell, ^{ [page.blood wake]; });
    dispatch_resume(_bell);
}

- (BOOL)prefersHomeIndicatorAutoHidden { return YES; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskPortrait; }
@end

@interface Scene : UIResponder <UIWindowSceneDelegate>
@property(nonatomic, strong) UIWindow *window;
@end

@implementation Scene {
    UIWindow *_cover;
    UIBackgroundTaskIdentifier _task;
}
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    (void)session; (void)options;
    _task = UIBackgroundTaskInvalid;
    Page *page = [Page new];
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = page;
    [self.window makeKeyAndVisible];
    [page receiveSetup:options.URLContexts];
#ifdef VB_DRIVE
    if (getenv("VB_SCRIPT")) vb_drive(page.blood);
#endif
}

// The picture that iOS keeps for the app switcher is taken after this: a plain window lies over everything, sheets too (AppCover,
// VultiPhoneApp.swift). And the vault locks, with a little of the background's time so that `bye` goes out (lockInBackground).
- (void)sceneDidEnterBackground:(UIScene *)scene {
    BOOL bare = NO;
#ifdef VB_DRIVE
    // The broken copy, for the check of what iOS keeps (run.sh, NO_COVER=1): without the cover the kept picture must show the app.
    bare = getenv("VB_NO_COVER") != NULL;
#endif
    if (!_cover && !bare) {
        UIWindow *w = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
        w.windowLevel = UIWindowLevelAlert + 1;
        w.rootViewController = [UIViewController new];
        w.rootViewController.view.backgroundColor = UIColor.systemBackgroundColor;
        w.hidden = NO;
        [w layoutIfNeeded];
        _cover = w;
    }
    if (!((Page *)self.window.rootViewController).blood) return;
    [self endTask];
    __weak Scene *me = self;
    _task = [UIApplication.sharedApplication beginBackgroundTaskWithName:@"lock" expirationHandler:^{ [me endTask]; }];
    BloodView *view = ((Page *)self.window.rootViewController).blood;
    view.away = YES;
    vulti_ios_left(view.handle);
    [view wake];
    [self endWhenNotSharing];
}

// A pair, a share or a sync waits while the person is in another app (pasting a code there): the time iOS allows goes to it.
- (void)endWhenNotSharing {
    __weak Scene *me = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        Scene *s = me;
        if (!s || s->_task == UIBackgroundTaskInvalid) return;
        if (vulti_ios_busy(((Page *)s.window.rootViewController).blood.handle)) [s endWhenNotSharing]; else [s endTask];
    });
}

- (void)endTask {
    if (_task == UIBackgroundTaskInvalid) return;
    [UIApplication.sharedApplication endBackgroundTask:_task];
    _task = UIBackgroundTaskInvalid;
}

// The app's own picture first, the locked one, and then the cover goes: nothing of before is seen for a frame.
- (void)scene:(UIScene *)scene openURLContexts:(NSSet<UIOpenURLContext *> *)contexts {
    [(Page *)self.window.rootViewController receiveSetup:contexts];
}
- (void)sceneDidBecomeActive:(UIScene *)scene {
    Page *page = (Page *)self.window.rootViewController;
    [page refresh];
    [page deliverSetup];
}
- (void)sceneWillEnterForeground:(UIScene *)scene {
    (void)scene;
    BloodView *view = ((Page *)self.window.rootViewController).blood;
    [view post:Foreground bytes:nil];
    view.away = NO;
    [view layoutIfNeeded];
    _cover.hidden = YES;
    _cover = nil;
}
@end

@interface App : UIResponder <UIApplicationDelegate>
@end
@implementation App
@end

int main(int argc, char **argv) {
    // The device, the shaders and the first pipelines are made on another thread while UIKit starts (reports/handoff/ios/opt-1.md).
    setenv("BLOOD_UI_METAL_EARLY", "1", 1);
    ui_metal_begin_early();
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass(App.class)); }
}
