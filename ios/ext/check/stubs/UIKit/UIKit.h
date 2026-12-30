// NOT Apple's header: see ../Foundation/Foundation.h here.
#pragma once
#import <Foundation/Foundation.h>
#include_next <UIKit/UIKit.h>
extern NSString *const UIFontTextStyleFootnote, *const UIFontTextStyleCallout, *const UIFontTextStyleTitle3, *const UIFontTextStyleBody, *const UIFontTextStyleCaption1;
@interface UIFont : NSObject + (UIFont *)preferredFontForTextStyle:(NSString *)s; @end
@interface UIImage : NSObject + (UIImage *)systemImageNamed:(NSString *)n; @end
@class UITraitCollection;
@interface UIColor (Ext) + (UIColor *)colorWithRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a; + (UIColor *)colorWithDynamicProvider:(UIColor * (^)(UITraitCollection *))p; @property(class, readonly) UIColor *labelColor, *secondaryLabelColor, *tertiaryLabelColor, *systemOrangeColor, *systemRedColor, *systemGroupedBackgroundColor, *tintColor; @end
@interface NSIndexPath (UIKit) @property(readonly) NSInteger section, row; @end
@class NSLayoutDimension;
@interface NSLayoutDimension : NSLayoutAnchor<NSLayoutDimension *> - (NSLayoutConstraint *)constraintGreaterThanOrEqualToConstant:(CGFloat)c; @end
typedef NS_OPTIONS(NSUInteger, UIViewAutoresizing) { UIViewAutoresizingFlexibleWidth = 1 << 1, UIViewAutoresizingFlexibleHeight = 1 << 4 };
@interface UIView (Ext) @property UIViewAutoresizing autoresizingMask; @property(readonly) UIView *superview; - (void)removeFromSuperview; - (BOOL)endEditing:(BOOL)f; - (void)sizeToFit; @property(readonly) UILayoutGuide *layoutMarginsGuide; @property(readonly) NSLayoutDimension *heightAnchor; @property NSInteger tag; @end
@interface UIResponder (Ext) @property(nonatomic, copy) NSString *accessibilityLabel; @property(nonatomic) UIAccessibilityTraits accessibilityTraits; @end
typedef NS_ENUM(NSInteger, UIBarButtonItemStyle) { UIBarButtonItemStylePlain, UIBarButtonItemStyleDone = 2 };
@interface UIBarButtonItem : NSObject - (instancetype)initWithTitle:(NSString *)t style:(UIBarButtonItemStyle)s target:(id)x action:(SEL)a; @property NSInteger tag; @property(getter=isEnabled) BOOL enabled; @end
@interface UINavigationItem : NSObject @property(copy) NSString *title; @property(strong) UIBarButtonItem *leftBarButtonItem, *rightBarButtonItem; @end
@interface UIViewController (Ext) @property(readonly) NSArray<UIViewController *> *childViewControllers; - (void)willMoveToParentViewController:(UIViewController *)p; - (void)didMoveToParentViewController:(UIViewController *)p; - (void)removeFromParentViewController; - (void)addChildViewController:(UIViewController *)c;
@property(readonly) UINavigationItem *navigationItem; @property CGSize preferredContentSize; @property(readonly) NSExtensionContext *extensionContext; @end
@interface UINavigationController : UIViewController - (instancetype)initWithRootViewController:(UIViewController *)r; @end
typedef NS_ENUM(NSInteger, UITableViewStyle) { UITableViewStylePlain, UITableViewStyleGrouped, UITableViewStyleInsetGrouped };
typedef NS_ENUM(NSInteger, UITableViewCellStyle) { UITableViewCellStyleDefault };
typedef NS_ENUM(NSInteger, UITableViewCellSelectionStyle) { UITableViewCellSelectionStyleNone, UITableViewCellSelectionStyleDefault = 3 };
typedef NS_ENUM(NSInteger, UIScrollViewKeyboardDismissMode) { UIScrollViewKeyboardDismissModeInteractive = 2 };
@interface UIListContentTextProperties : NSObject @property(strong) UIFont *font; @property(strong) UIColor *color; @end
@protocol UIContentConfiguration <NSObject> @end
@interface UIListContentConfiguration : NSObject <UIContentConfiguration> + (instancetype)valueCellConfiguration; + (instancetype)subtitleCellConfiguration; @property(copy) NSString *text, *secondaryText; @property(strong) UIImage *image; @property(readonly) UIListContentTextProperties *textProperties, *secondaryTextProperties; @end
@interface UITableViewCell : UIView - (instancetype)initWithStyle:(UITableViewCellStyle)s reuseIdentifier:(NSString *)r; @property UITableViewCellSelectionStyle selectionStyle; @property(strong) UIView *accessoryView; @property(readonly) UIView *contentView; @property(copy) id<UIContentConfiguration> contentConfiguration; @end
@interface UITableView : UIScrollView - (void)reloadData; - (NSIndexPath *)indexPathForCell:(UITableViewCell *)c; - (void)deselectRowAtIndexPath:(NSIndexPath *)p animated:(BOOL)a; @property(readonly) NSArray<UITableViewCell *> *visibleCells; @property UIScrollViewKeyboardDismissMode keyboardDismissMode; @end
@interface UITableViewController : UIViewController - (instancetype)initWithStyle:(UITableViewStyle)s; @property(strong) UITableView *tableView;
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t; - (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s; - (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s; - (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p;
- (NSIndexPath *)tableView:(UITableView *)t willSelectRowAtIndexPath:(NSIndexPath *)p; - (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p; @end
typedef NS_OPTIONS(NSUInteger, UIControlEvents) { UIControlEventTouchUpInside = 1 << 6, UIControlEventEditingChanged = 1 << 17 };
typedef NS_OPTIONS(NSUInteger, UIControlState) { UIControlStateNormal };
@interface UIControl : UIView @property(getter=isEnabled) BOOL enabled; - (void)addTarget:(id)t action:(SEL)a forControlEvents:(UIControlEvents)e; @end
typedef NS_ENUM(NSInteger, UIButtonType) { UIButtonTypeSystem = 1 };
@interface UIButton : UIControl + (instancetype)buttonWithType:(UIButtonType)t; - (void)setTitle:(NSString *)t forState:(UIControlState)s; @end
@interface UIImageView : UIView - (instancetype)initWithImage:(UIImage *)i; @end
typedef NS_ENUM(NSInteger, UIActivityIndicatorViewStyle) { UIActivityIndicatorViewStyleMedium = 100 };
@interface UIActivityIndicatorView : UIView - (instancetype)initWithActivityIndicatorStyle:(UIActivityIndicatorViewStyle)s; - (void)startAnimating; @end
typedef NS_ENUM(NSInteger, UIKeyboardType) { UIKeyboardTypeDefault, UIKeyboardTypeURL = 3 };
typedef NS_ENUM(NSInteger, UIReturnKeyType) { UIReturnKeySearch = 6, UIReturnKeyDone = 9 };
typedef NS_ENUM(NSInteger, UITextFieldViewMode) { UITextFieldViewModeWhileEditing = 1 };
@class UITextField;
@protocol UITextFieldDelegate <NSObject> @optional - (BOOL)textFieldShouldReturn:(UITextField *)f; @end
@interface UITextField : UIControl <UITextInputTraits> @property(copy) NSString *text, *placeholder, *textContentType; @property(strong) UIFont *font; @property BOOL adjustsFontForContentSizeCategory; @property(weak) id<UITextFieldDelegate> delegate; @property UITextFieldViewMode clearButtonMode;
@property UIKeyboardType keyboardType; @property UIReturnKeyType returnKeyType; @property(nonatomic) UITextAutocapitalizationType autocapitalizationType; @property(nonatomic) UITextAutocorrectionType autocorrectionType; @property(nonatomic) UITextSpellCheckingType spellCheckingType; @property(nonatomic) UITextSmartQuotesType smartQuotesType; @property(nonatomic) UITextSmartDashesType smartDashesType; @property(nonatomic, getter=isSecureTextEntry) BOOL secureTextEntry; @end
