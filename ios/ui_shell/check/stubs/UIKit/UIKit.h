#pragma once
#import <Foundation/Foundation.h>
#import <QuartzCore/CAMetalLayer.h>
typedef struct { CGFloat top, left, bottom, right; } UIEdgeInsets;
UIEdgeInsets UIEdgeInsetsMake(CGFloat t, CGFloat l, CGFloat b, CGFloat r);
BOOL UIEdgeInsetsEqualToEdgeInsets(UIEdgeInsets a, UIEdgeInsets b);
typedef uint64_t UIAccessibilityTraits;
extern UIAccessibilityTraits UIAccessibilityTraitStaticText, UIAccessibilityTraitButton, UIAccessibilityTraitToggleButton, UIAccessibilityTraitNotEnabled, UIAccessibilityTraitSelected;
typedef uint32_t UIAccessibilityNotifications;
extern UIAccessibilityNotifications UIAccessibilityLayoutChangedNotification, UIAccessibilityAnnouncementNotification, UIAccessibilityPageScrolledNotification;
void UIAccessibilityPostNotification(UIAccessibilityNotifications n, id a);
BOOL UIAccessibilityIsReduceMotionEnabled(void);
extern NSAttributedStringKey const UIAccessibilitySpeechAttributeQueueAnnouncement;
typedef NS_ENUM(NSInteger, UIAccessibilityScrollDirection) { UIAccessibilityScrollDirectionRight = 1, UIAccessibilityScrollDirectionLeft, UIAccessibilityScrollDirectionUp, UIAccessibilityScrollDirectionDown };
@interface UIColor : NSObject @property(class, readonly) UIColor *systemBackgroundColor, *blackColor; @end
@class UIWindow, UIView, UIEvent;
@interface UITouch : NSObject - (CGPoint)locationInView:(UIView *)v; @end
typedef NS_ENUM(long, UIKeyboardHIDUsage) { UIKeyboardHIDUsageKeyboardReturnOrEnter = 0x28, UIKeyboardHIDUsageKeyboardEscape, UIKeyboardHIDUsageKeyboardTab = 0x2B,
    UIKeyboardHIDUsageKeyboardRightArrow = 0x4F, UIKeyboardHIDUsageKeyboardLeftArrow, UIKeyboardHIDUsageKeyboardDownArrow, UIKeyboardHIDUsageKeyboardUpArrow };
typedef NS_OPTIONS(NSInteger, UIKeyModifierFlags) { UIKeyModifierShift = 1 << 17, UIKeyModifierControl = 1 << 18, UIKeyModifierAlternate = 1 << 19, UIKeyModifierCommand = 1 << 20 };
@interface UIKey : NSObject @property(readonly) UIKeyboardHIDUsage keyCode; @property(readonly) UIKeyModifierFlags modifierFlags; @end
@interface UIPress : NSObject @property(readonly) UIKey *key; @end
@interface UIEvent : NSObject @end
@interface UIPressesEvent : UIEvent @end
@interface UIKeyCommand : NSObject
+ (instancetype)keyCommandWithInput:(NSString *)input modifierFlags:(UIKeyModifierFlags)flags action:(SEL)action;
@end
@interface UIResponder : NSObject
- (NSArray<UIKeyCommand *> *)keyCommands;
@property(readonly) BOOL canBecomeFirstResponder, isFirstResponder;
- (BOOL)becomeFirstResponder; - (BOOL)resignFirstResponder; - (void)reloadInputViews;
- (void)touchesBegan:(NSSet<UITouch *> *)t withEvent:(UIEvent *)e; - (void)touchesMoved:(NSSet<UITouch *> *)t withEvent:(UIEvent *)e;
- (void)touchesEnded:(NSSet<UITouch *> *)t withEvent:(UIEvent *)e; - (void)touchesCancelled:(NSSet<UITouch *> *)t withEvent:(UIEvent *)e;
- (void)pressesBegan:(NSSet<UIPress *> *)p withEvent:(UIPressesEvent *)e;
- (BOOL)canPerformAction:(SEL)a withSender:(id)s;
@end
@interface UIResponder (Edit) - (void)paste:(id)s; @end
@interface NSObject (Access)
- (BOOL)accessibilityActivate; - (BOOL)accessibilityScroll:(UIAccessibilityScrollDirection)d; - (BOOL)accessibilityPerformEscape;
@property(nonatomic, strong) NSArray *accessibilityElements;
@end
@interface NSLayoutConstraint : NSObject + (void)activateConstraints:(NSArray<NSLayoutConstraint *> *)c; @end
@class NSLayoutXAxisAnchor, NSLayoutYAxisAnchor;
@interface NSLayoutAnchor<T> : NSObject - (NSLayoutConstraint *)constraintEqualToAnchor:(NSLayoutAnchor<T> *)o; @end
@interface NSLayoutXAxisAnchor : NSLayoutAnchor<NSLayoutXAxisAnchor *> @end
@interface NSLayoutYAxisAnchor : NSLayoutAnchor<NSLayoutYAxisAnchor *> @end
@interface UILayoutGuide : NSObject @property(readonly) NSLayoutXAxisAnchor *leadingAnchor, *trailingAnchor; @property(readonly) NSLayoutYAxisAnchor *topAnchor, *bottomAnchor; @end
@interface UIKeyboardLayoutGuide : UILayoutGuide @end
typedef NS_ENUM(NSInteger, UIGestureRecognizerState) { UIGestureRecognizerStatePossible, UIGestureRecognizerStateBegan, UIGestureRecognizerStateChanged, UIGestureRecognizerStateEnded };
@class UIGestureRecognizer;
@protocol UIGestureRecognizerDelegate <NSObject>
@optional
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer;
@end
@interface UIGestureRecognizer : NSObject
@property(nonatomic, weak) id<UIGestureRecognizerDelegate> delegate;
- (instancetype)initWithTarget:(id)t action:(SEL)a;
@property(readonly) UIGestureRecognizerState state; @property(getter=isEnabled) BOOL enabled;
- (CGPoint)locationInView:(UIView *)v; - (void)requireGestureRecognizerToFail:(UIGestureRecognizer *)o;
@end
@interface UIPinchGestureRecognizer : UIGestureRecognizer
@property(nonatomic) CGFloat scale;
@end
@interface UIPanGestureRecognizer : UIGestureRecognizer - (CGPoint)translationInView:(UIView *)v; - (CGPoint)velocityInView:(UIView *)v; @end
typedef NS_OPTIONS(NSUInteger, UIRectEdge) { UIRectEdgeLeft = 2 };
@interface UIScreenEdgePanGestureRecognizer : UIPanGestureRecognizer @property UIRectEdge edges; @end
@interface UIHoverGestureRecognizer : UIGestureRecognizer @end
// Test declarations used by the iOS 16 edit menu on a rich text selection.
#ifndef API_AVAILABLE
#define API_AVAILABLE(...)
#endif
@protocol UIInteraction @end
@protocol UIEditMenuInteractionDelegate;
@interface UIEditMenuConfiguration : NSObject
+ (instancetype)configurationWithIdentifier:(id<NSCopying>)identifier sourcePoint:(CGPoint)point;
@end
@interface UIEditMenuInteraction : NSObject <UIInteraction>
- (instancetype)initWithDelegate:(id<UIEditMenuInteractionDelegate>)delegate;
- (void)presentEditMenuWithConfiguration:(UIEditMenuConfiguration *)configuration;
- (void)dismissMenu;
@end
@class UITraitCollection;
@interface UIView : UIResponder
- (void)addInteraction:(id<UIInteraction>)interaction;
@property(readonly) UITraitCollection *traitCollection;
@property(class, readonly) Class layerClass;
- (instancetype)initWithFrame:(CGRect)f;
@property(nonatomic) CGRect frame, bounds; @property(readonly) CALayer *layer; @property(readonly) UIWindow *window; @property(copy) UIColor *backgroundColor; @property(strong) UIColor *tintColor;
@property(getter=isHidden) BOOL hidden; @property(getter=isMultipleTouchEnabled) BOOL multipleTouchEnabled; @property BOOL translatesAutoresizingMaskIntoConstraints;
@property(readonly) UIEdgeInsets safeAreaInsets; - (void)safeAreaInsetsDidChange;
@property(readonly) NSArray<__kindof UIView *> *subviews; - (void)addSubview:(UIView *)v; - (void)addGestureRecognizer:(UIGestureRecognizer *)g; - (void)didMoveToWindow; - (void)setNeedsLayout; - (void)layoutSubviews; - (void)layoutIfNeeded;
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g;
@property(readonly) NSLayoutXAxisAnchor *leadingAnchor, *trailingAnchor; @property(readonly) NSLayoutYAxisAnchor *topAnchor, *bottomAnchor;
@property(readonly) UIKeyboardLayoutGuide *keyboardLayoutGuide;
@end
@interface UIScreen : NSObject @property(readonly) CGFloat scale, nativeScale; @end
@class UIWindowScene, UIViewController;
typedef CGFloat UIWindowLevel; extern const UIWindowLevel UIWindowLevelAlert;
@interface UIWindow : UIView
@property(readonly) BOOL isKeyWindow;
@property(nonatomic, weak) UIWindowScene *windowScene;
@property(strong) UIScreen *screen; - (instancetype)initWithWindowScene:(UIWindowScene *)s; @property(strong) UIViewController *rootViewController; - (void)makeKeyAndVisible; @property UIWindowLevel windowLevel; @end
@class UIScrollView;
@protocol UIScrollViewDelegate <NSObject> @optional
- (void)scrollViewDidScroll:(UIScrollView *)s; - (void)scrollViewWillBeginDragging:(UIScrollView *)s; - (void)scrollViewDidEndDragging:(UIScrollView *)s willDecelerate:(BOOL)d; - (void)scrollViewDidEndDecelerating:(UIScrollView *)s;
@end
typedef NS_ENUM(NSInteger, UIScrollViewContentInsetAdjustmentBehavior) { UIScrollViewContentInsetAdjustmentAutomatic, UIScrollViewContentInsetAdjustmentNever = 2 };
@interface UIScrollView : UIView
@property CGPoint contentOffset; @property CGSize contentSize; @property(weak) id<UIScrollViewDelegate> delegate; @property BOOL scrollsToTop, directionalLockEnabled;
@property UIScrollViewContentInsetAdjustmentBehavior contentInsetAdjustmentBehavior; @property(readonly) UIPanGestureRecognizer *panGestureRecognizer; @property(readonly, getter=isDecelerating) BOOL decelerating;
- (void)setContentOffset:(CGPoint)p animated:(BOOL)a;
@end
@interface UIAccessibilityCustomAction : NSObject
- (instancetype)initWithName:(NSString *)name target:(id)target selector:(SEL)selector;
@end
@interface UIAccessibilityElement : UIResponder
@property(copy) NSArray<UIAccessibilityCustomAction *> *accessibilityCustomActions;
- (instancetype)initWithAccessibilityContainer:(id)c;
@property(weak) id accessibilityContainer; @property(strong) NSString *accessibilityLabel, *accessibilityValue; @property UIAccessibilityTraits accessibilityTraits; @property CGRect accessibilityFrameInContainerSpace;
@end
typedef NSString *UIPasteboardOption;
extern UIPasteboardOption const UIPasteboardOptionLocalOnly, UIPasteboardOptionExpirationDate;
@interface UIPasteboard : NSObject
@property(class, readonly) UIPasteboard *generalPasteboard; @property(copy) NSString *string; @property(copy) NSArray<NSDictionary<NSString *, id> *> *items; @property(readonly) NSInteger changeCount; @property(readonly) BOOL hasStrings;
- (void)setItems:(NSArray<NSDictionary<NSString *, id> *> *)i options:(NSDictionary<UIPasteboardOption, id> *)o;
@end
extern NSNotificationName const UIApplicationDidEnterBackgroundNotification, UIApplicationWillEnterForegroundNotification, UIKeyboardWillChangeFrameNotification;
extern NSString *const UIKeyboardAnimationDurationUserInfoKey;
typedef NS_ENUM(NSInteger, UITextAutocorrectionType) { UITextAutocorrectionTypeDefault, UITextAutocorrectionTypeNo };
typedef NS_ENUM(NSInteger, UITextAutocapitalizationType) { UITextAutocapitalizationTypeNone, UITextAutocapitalizationTypeWords };
typedef NS_ENUM(NSInteger, UITextSpellCheckingType) { UITextSpellCheckingTypeDefault, UITextSpellCheckingTypeNo };
typedef NS_ENUM(NSInteger, UITextSmartQuotesType) { UITextSmartQuotesTypeDefault, UITextSmartQuotesTypeNo };
typedef NS_ENUM(NSInteger, UITextSmartDashesType) { UITextSmartDashesTypeDefault, UITextSmartDashesTypeNo };
typedef NS_ENUM(NSInteger, UITextSmartInsertDeleteType) { UITextSmartInsertDeleteTypeDefault, UITextSmartInsertDeleteTypeNo };
@protocol UITextInputTraits <NSObject> @optional
@property(nonatomic) UITextAutocapitalizationType autocapitalizationType; @property(nonatomic) UITextAutocorrectionType autocorrectionType; @property(nonatomic) UITextSpellCheckingType spellCheckingType;
@property(nonatomic) UITextSmartQuotesType smartQuotesType; @property(nonatomic) UITextSmartDashesType smartDashesType; @property(nonatomic) UITextSmartInsertDeleteType smartInsertDeleteType;
@property(nonatomic, getter=isSecureTextEntry) BOOL secureTextEntry;
@end
@protocol UIKeyInput <UITextInputTraits> @property(nonatomic, readonly) BOOL hasText; - (void)insertText:(NSString *)t; - (void)deleteBackward; @end
typedef NS_ENUM(NSInteger, UITextStorageDirection) { UITextStorageDirectionForward, UITextStorageDirectionBackward };
typedef NS_ENUM(NSInteger, UITextLayoutDirection) { UITextLayoutDirectionRight = 2, UITextLayoutDirectionLeft, UITextLayoutDirectionUp, UITextLayoutDirectionDown };
typedef NS_ENUM(NSInteger, NSWritingDirection) { NSWritingDirectionNatural = -1 };
@interface UITextPosition : NSObject @end
@interface UITextRange : NSObject @property(nonatomic, readonly, getter=isEmpty) BOOL empty; @property(nonatomic, readonly) UITextPosition *start, *end; @end
@interface UITextSelectionRect : NSObject @end
@protocol UITextInput;
@protocol UITextInputDelegate <NSObject>
- (void)selectionWillChange:(id<UITextInput>)t; - (void)selectionDidChange:(id<UITextInput>)t; - (void)textWillChange:(id<UITextInput>)t; - (void)textDidChange:(id<UITextInput>)t;
@end
@protocol UITextInputTokenizer <NSObject> @end
@protocol UITextInput <UIKeyInput>
- (NSString *)textInRange:(UITextRange *)r; - (void)replaceRange:(UITextRange *)r withText:(NSString *)t;
@property(readwrite, copy) UITextRange *selectedTextRange; @property(nonatomic, readonly) UITextRange *markedTextRange; @property(nonatomic, copy) NSDictionary<NSAttributedStringKey, id> *markedTextStyle;
- (void)setMarkedText:(NSString *)t selectedRange:(NSRange)r; - (void)unmarkText;
@property(nonatomic, readonly) UITextPosition *beginningOfDocument, *endOfDocument;
- (UITextRange *)textRangeFromPosition:(UITextPosition *)a toPosition:(UITextPosition *)b; - (UITextPosition *)positionFromPosition:(UITextPosition *)p offset:(NSInteger)o;
- (UITextPosition *)positionFromPosition:(UITextPosition *)p inDirection:(UITextLayoutDirection)d offset:(NSInteger)o;
- (NSComparisonResult)comparePosition:(UITextPosition *)a toPosition:(UITextPosition *)b; - (NSInteger)offsetFromPosition:(UITextPosition *)a toPosition:(UITextPosition *)b;
@property(nonatomic, weak) id<UITextInputDelegate> inputDelegate; @property(nonatomic, readonly) id<UITextInputTokenizer> tokenizer;
- (UITextPosition *)positionWithinRange:(UITextRange *)r farthestInDirection:(UITextLayoutDirection)d; - (UITextRange *)characterRangeByExtendingPosition:(UITextPosition *)p inDirection:(UITextLayoutDirection)d;
- (NSWritingDirection)baseWritingDirectionForPosition:(UITextPosition *)p inDirection:(UITextStorageDirection)d; - (void)setBaseWritingDirection:(NSWritingDirection)w forRange:(UITextRange *)r;
- (CGRect)firstRectForRange:(UITextRange *)r; - (CGRect)caretRectForPosition:(UITextPosition *)p; - (NSArray<UITextSelectionRect *> *)selectionRectsForRange:(UITextRange *)r;
- (UITextPosition *)closestPositionToPoint:(CGPoint)p; - (UITextPosition *)closestPositionToPoint:(CGPoint)p withinRange:(UITextRange *)r; - (UITextRange *)characterRangeAtPoint:(CGPoint)p;
@end
@interface UITextInputStringTokenizer : NSObject <UITextInputTokenizer> - (instancetype)initWithTextInput:(UIResponder<UITextInput> *)t; @end
// ---- the app
@class UIApplication, UIScene, UISceneSession, UISceneConnectionOptions, UITraitCollection;
typedef NS_ENUM(NSInteger, UIUserInterfaceStyle) { UIUserInterfaceStyleUnspecified, UIUserInterfaceStyleLight, UIUserInterfaceStyleDark };
typedef NS_ENUM(NSInteger, UIStatusBarStyle) { UIStatusBarStyleDefault, UIStatusBarStyleLightContent, UIStatusBarStyleDarkContent = 3 };
typedef NS_OPTIONS(NSUInteger, UIInterfaceOrientationMask) { UIInterfaceOrientationMaskPortrait = 2 };
@interface UITraitCollection : NSObject @property(readonly) CGFloat displayScale; @property(readonly) UIUserInterfaceStyle userInterfaceStyle; @end
@protocol UITraitEnvironment <NSObject> @property(nonatomic, readonly) UITraitCollection *traitCollection; @end
@interface UITraitUserInterfaceStyle : NSObject @end
@interface UITraitPreferredContentSizeCategory : NSObject @end
typedef NSString *UIFontTextStyle; extern UIFontTextStyle const UIFontTextStyleBody;
@interface UIFont : NSObject + (UIFont *)preferredFontForTextStyle:(UIFontTextStyle)s compatibleWithTraitCollection:(UITraitCollection *)t; @property(readonly) CGFloat pointSize; @end
@interface UIView (Traits) - (id)registerForTraitChanges:(NSArray<Class> *)t withHandler:(void (^)(__kindof UIView *e, UITraitCollection *was))h; @end
@interface UIViewController : UIResponder <UITraitEnvironment>
@property(readonly) UIViewController *presentedViewController; @property(readonly) UIViewController *presentingViewController; @property(readonly, getter=isBeingDismissed) BOOL beingDismissed;
- (void)presentViewController:(UIViewController *)c animated:(BOOL)a completion:(void (^)(void))done; - (void)dismissViewControllerAnimated:(BOOL)a completion:(void (^)(void))done;
@property(strong) UIView *view; - (void)viewDidLoad; - (void)loadView; @property(readonly) UITraitCollection *traitCollection; @property(readonly) UIInterfaceOrientationMask supportedInterfaceOrientations;
- (void)traitCollectionDidChange:(UITraitCollection *)t;
- (id)registerForTraitChanges:(NSArray<Class> *)t withHandler:(void (^)(__kindof id<UITraitEnvironment> e, UITraitCollection *was))h;
@end
@protocol UIApplicationDelegate <NSObject> @optional
- (BOOL)application:(UIApplication *)a willFinishLaunchingWithOptions:(NSDictionary<NSString *, id> *)o; - (BOOL)application:(UIApplication *)a didFinishLaunchingWithOptions:(NSDictionary<NSString *, id> *)o; - (void)applicationWillTerminate:(UIApplication *)a;
@property(nonatomic, strong) UIWindow *window;
@end
typedef NSUInteger UIBackgroundTaskIdentifier; extern const UIBackgroundTaskIdentifier UIBackgroundTaskInvalid;
extern NSNotificationName const UIApplicationProtectedDataWillBecomeUnavailable;
typedef NS_ENUM(NSInteger, UIApplicationState) { UIApplicationStateActive, UIApplicationStateInactive, UIApplicationStateBackground };
extern NSString *const UIApplicationOpenSettingsURLString;
@interface UIApplication : UIResponder @property(nonatomic, readonly) UIApplicationState applicationState; @property(readonly) NSSet<UIScene *> *connectedScenes; @property(readonly, getter=isProtectedDataAvailable) BOOL protectedDataAvailable; @property(class, readonly) UIApplication *sharedApplication; @property(getter=isIdleTimerDisabled) BOOL idleTimerDisabled;
- (UIBackgroundTaskIdentifier)beginBackgroundTaskWithName:(NSString *)n expirationHandler:(void (^)(void))h; - (void)endBackgroundTask:(UIBackgroundTaskIdentifier)t;
- (void)openURL:(NSURL *)u options:(NSDictionary<NSString *, id> *)o completionHandler:(void (^)(BOOL))done; @end
typedef NS_ENUM(NSInteger, UISceneActivationState) { UISceneActivationStateUnattached = -1, UISceneActivationStateForegroundActive, UISceneActivationStateForegroundInactive, UISceneActivationStateBackground };
typedef NSString *UISceneSessionRole;
extern UISceneSessionRole const UIWindowSceneSessionRoleApplication;
extern NSNotificationName const UISceneWillConnectNotification;
@protocol UISceneDelegate;
@interface UIScene : UIResponder @property(readonly) UISceneActivationState activationState; @property(readonly) UISceneSession *session; @property(nonatomic, strong) id<UISceneDelegate> delegate; @end
@interface UIWindowScene : UIScene @property(readonly) NSArray<UIWindow *> *windows; @end
@interface UISceneSession : NSObject @property(readonly) UISceneSessionRole role; @end
@protocol UISceneDelegate <NSObject> @optional
- (void)scene:(UIScene *)s willConnectToSession:(UISceneSession *)x options:(UISceneConnectionOptions *)o; - (void)sceneDidEnterBackground:(UIScene *)s; - (void)sceneWillEnterForeground:(UIScene *)s; - (void)sceneDidDisconnect:(UIScene *)s; - (void)scene:(UIScene *)s continueUserActivity:(NSUserActivity *)a;
@end
@protocol UIWindowSceneDelegate <UISceneDelegate> @optional @property(nonatomic, strong) UIWindow *window; @end
int UIApplicationMain(int c, char **v, NSString *p, NSString *d);
@interface UIDevice : NSObject @property(class, readonly) UIDevice *currentDevice; @property(readonly) NSString *name; @end
// ---- the two buttons over the camera, links from other apps, and the folder that is not there (main.m)
typedef NS_OPTIONS(NSUInteger, UIViewAutoresizing) { UIViewAutoresizingFlexibleWidth = 1 << 1, UIViewAutoresizingFlexibleHeight = 1 << 4 };
@interface UIView (Main)
- (void)removeFromSuperview; @property(nonatomic) NSInteger tag; @property(nonatomic) UIViewAutoresizing autoresizingMask; @property(nonatomic) BOOL accessibilityViewIsModal;
@property(readonly) UILayoutGuide *safeAreaLayoutGuide; @property(readonly) NSLayoutAnchor *widthAnchor, *heightAnchor;
@end
@interface NSLayoutAnchor (Main) - (NSLayoutConstraint *)constraintEqualToConstant:(CGFloat)c; - (NSLayoutConstraint *)constraintEqualToAnchor:(id)o constant:(CGFloat)c; @end
@interface UIColor (Main) + (UIColor *)colorWithWhite:(CGFloat)w alpha:(CGFloat)a; + (UIColor *)colorWithRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a; + (UIColor *)colorWithDynamicProvider:(UIColor *(^)(UITraitCollection *t))p; @property(class, readonly) UIColor *whiteColor; @end
@interface UIImage : NSObject + (UIImage *)systemImageNamed:(NSString *)n; @end
@interface UIAction : NSObject + (instancetype)actionWithHandler:(void (^)(__kindof UIAction *a))h; @end
typedef NS_ENUM(NSInteger, UIButtonConfigurationCornerStyle) { UIButtonConfigurationCornerStyleCapsule = 4 };
@interface UIButtonConfiguration : NSObject <NSCopying>
@property(class, readonly) UIButtonConfiguration *filledButtonConfiguration; @property UIButtonConfigurationCornerStyle cornerStyle;
@property(strong) UIColor *baseBackgroundColor, *baseForegroundColor; @property(strong) UIImage *image;
@end
@interface UIButton : UIView @property(copy) NSString *accessibilityLabel; + (instancetype)buttonWithConfiguration:(UIButtonConfiguration *)c primaryAction:(UIAction *)a; @end
@interface UIOpenURLContext : NSObject @property(readonly) NSURL *URL; @end
@interface UISceneConnectionOptions : NSObject @property(readonly) NSSet<UIOpenURLContext *> *URLContexts; @property(readonly) NSSet<NSUserActivity *> *userActivities; @end
@interface UIContentUnavailableConfiguration : NSObject + (instancetype)emptyConfiguration; @property(copy) NSString *text, *secondaryText; @end
@interface UIViewController (Main) @property(copy) id contentUnavailableConfiguration; @end
extern NSNotificationName const UIAccessibilityReduceTransparencyStatusDidChangeNotification;
