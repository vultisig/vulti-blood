// See Panel.h. The parts are blood/ui_app/core/fill_panel.blood's and sheet.blood's, in their order; "Form", bar and rows as the released app's SwiftUI has them.
#define __STDC_WANT_LIB_EXT1__ 1
#import "Panel.h"
#include <string.h>

const VultiCalls VultiFlowCalls = { vulti_fill_tell, vulti_fill_panel, vulti_fill_work, vulti_fill_run, vulti_fill_land, vulti_fill_forget, vulti_fill_close };
const VultiCalls VultiSheetCalls = { vulti_sheet_tell, vulti_sheet_panel, vulti_sheet_work, vulti_sheet_run, vulti_sheet_land, vulti_sheet_forget, vulti_sheet_close };

const uint8_t *VultiBytes(NSData *d) { return d.bytes; }
NSData *VultiUTF8(NSString *s) { return [s dataUsingEncoding:NSUTF8StringEncoding] ?: [NSData data]; }

NSData *VultiFolder(void) {
    NSString *group = [NSBundle.mainBundle objectForInfoDictionaryKey:@"VultiAppGroup"];
    return VultiUTF8(group == nil ? nil : [NSFileManager.defaultManager containerURLForSecurityApplicationGroupIdentifier:group].path);
}
NSData *VultiLanguage(void) {
    uint8_t tongue[16] = {0};
    NSData *wanted = VultiUTF8([NSLocale.preferredLanguages componentsJoinedByString:@"\n"]);
    int64_t n = vulti_fill_language(VultiBytes(wanted), wanted.length, tongue, sizeof tongue);
    return n > 0 ? [NSData dataWithBytes:tongue length:(NSUInteger)n] : VultiUTF8(@"en");
}
/// The app's own table, two folders above this extension's: packed, or one language's.
NSData *VultiWords(NSData *language) {
    NSURL *app = NSBundle.mainBundle.bundleURL.URLByDeletingLastPathComponent.URLByDeletingLastPathComponent;
    NSString *tongue = [[NSString alloc] initWithData:language encoding:NSUTF8StringEncoding];
    for (NSString *at in @[ @"words.pack", [NSString stringWithFormat:@"words/%@.json", tongue] ]) {
        NSData *d = [NSData dataWithContentsOfURL:[app URLByAppendingPathComponent:at]];
        if (d != nil) return d;
    }
    return [NSData data];
}

/// The colour of the vault in front, and what a warning is in; nil: iOS's own.
static UIColor *caution;
static UIColor *rgb(int64_t v) { return [UIColor colorWithRed:(CGFloat)(v >> 16 & 255) / 255 green:(CGFloat)(v >> 8 & 255) / 255 blue:(CGFloat)(v & 255) / 255 alpha:1]; }
static UIColor *tint(void) {
    NSData *f = VultiFolder();
    int64_t both = vulti_fill_tint(VultiBytes(f), f.length);
    caution = UIColor.systemOrangeColor;
    if (both < 0) return nil;
    UIColor *light = rgb(both >> 24), *dark = rgb(both);
    UIColor *c = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *t) { return t.userInterfaceStyle == UIUserInterfaceStyleDark ? dark : light; }];
    if (both >> 48 & 1) caution = c;
    return c;
}

void VultiShow(VultiPanel *panel, UIViewController *in) {
    for (UIViewController *old in in.childViewControllers.copy) { [old willMoveToParentViewController:nil]; [old.view removeFromSuperview]; [old removeFromParentViewController]; }
    UINavigationController *bar = [[UINavigationController alloc] initWithRootViewController:panel];
    [in addChildViewController:bar];
    bar.view.tintColor = tint();
    bar.view.frame = in.view.bounds;
    bar.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [in.view addSubview:bar.view];
    [bar didMoveToParentViewController:in];
}

@implementation VultiPanel {
    const VultiCalls *_calls;
    uint64_t _flow;
    void (^_ended)(uint64_t, BOOL);
    BOOL _over;
    NSTimer *_timer, *_beat;
    NSTimeInterval _every;
    /// What is drawn, to compare: with a password that is shown in it, so it is wiped.
    NSMutableData *_shown;
    /// The parts by their sections; a section's name is its first part, a `group`.
    NSArray<NSArray<NSDictionary *> *> *_sections;
    NSMutableDictionary<NSNumber *, UITextField *> *_fields;
}

- (instancetype)initWithCalls:(const VultiCalls *)calls handle:(uint64_t)h ended:(void (^)(uint64_t, BOOL))ended {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self != nil) { _calls = calls; _flow = h; _ended = ended; _fields = [NSMutableDictionary dictionary]; _sections = @[]; }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    // Down puts the keyboard away, for a list under it.
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    [self tell:0 index:0 text:nil];
}
- (void)dealloc { [_timer invalidate]; [_beat invalidate]; [self forgetShown]; if (_flow != 0) _calls->close(_flow); }
- (void)forgetShown { if (_shown.length > 0) memset_s(_shown.mutableBytes, _shown.length, 0, _shown.length); _shown = nil; }

// ------------------------------------------------------------- between iOS and Blood

- (void)tell:(int32_t)what index:(uint64_t)i text:(NSString *)text {
    if (_over) return;
    NSData *t = VultiUTF8(text);
    [self went:_flow == 0 ? 0 : _calls->tell(_flow, what, i, VultiBytes(t), t.length)];
}
- (void)end:(BOOL)whole {
    _over = YES;
    [_timer invalidate]; _timer = nil; [_beat invalidate]; _beat = nil;
    _ended(_flow, whole);
}
/// 0 or less: Blood trapped, or the flow is gone, and there is nothing to show any more.
- (void)went:(int64_t)state {
    if (_over) return;
    if (state <= 0) { [self end:NO]; return; }
    if (state & FillEnded) { [self end:YES]; return; }
    if (state & FillWork) {
        uint64_t work = _calls->work(_flow);
        const VultiCalls *calls = _calls;
        // The person is asked for Face ID in there, and it waits for them. This controller stays for as long.
        __weak VultiPanel *me = self;
        [_beat invalidate];
        _beat = [NSTimer scheduledTimerWithTimeInterval:30 repeats:YES block:^(NSTimer *t) { if (me == nil) [t invalidate]; else [me tell:0 index:0 text:nil]; }];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            uint64_t got = calls->run(work);
            dispatch_async(dispatch_get_main_queue(), ^{
                if (self->_over) { calls->forget(got); return; }
                [self->_beat invalidate]; self->_beat = nil;
                [self went:calls->land(self->_flow, got)];
            });
        });
    }
    NSTimeInterval every = state & FillWaits ? 0.4 : state & FillTicks ? 1 : 0;
    if (every != _every) {
        [_timer invalidate]; _timer = nil; _every = every;
        __weak VultiPanel *me = self;
        if (every > 0) _timer = [NSTimer scheduledTimerWithTimeInterval:every repeats:YES block:^(NSTimer *t) { if (me == nil) [t invalidate]; else [me tell:0 index:0 text:nil]; }];
    }
    [self show];
}

- (void)show {
    int64_t n = _calls->panel(_flow, NULL, 0);
    if (n <= 0) { [self end:NO]; return; }
    NSMutableData *d = [NSMutableData dataWithLength:(NSUInteger)n];
    if (_calls->panel(_flow, d.mutableBytes, d.length) != n) { memset_s(d.mutableBytes, d.length, 0, d.length); return; }
    BOOL same = [d isEqual:_shown];
    [self forgetShown];
    _shown = d;
    if (same) return;
    NSArray<NSDictionary *> *parts = [NSJSONSerialization JSONObjectWithData:d options:0 error:NULL];
    if (![parts isKindOfClass:NSArray.class]) { [self end:NO]; return; }

    NSMutableArray<NSArray<NSDictionary *> *> *sections = [NSMutableArray array];
    NSMutableArray<NSDictionary *> *now = [NSMutableArray array];
    UIBarButtonItem *left = nil, *right = nil;
    NSString *kind = nil;
    for (NSDictionary *p in parts) {
        NSString *shape = p[@"shape"];
        if ([shape isEqual:@"head"]) { self.navigationItem.title = p[@"text"]; continue; }
        BOOL foot = [shape isEqual:@"foot"], cancel = [p[@"what"] intValue] == FillCancel;
        // The bar has Cancel at the left, and at the right what is not a way to somewhere else, which is a row of its own.
        if (foot && (cancel || [p[@"what"] intValue] != 6)) {
            UIBarButtonItem *b = [[UIBarButtonItem alloc] initWithTitle:p[@"text"] style:cancel ? UIBarButtonItemStylePlain : UIBarButtonItemStyleDone target:self action:@selector(barPressed:)];
            b.tag = [p[@"what"] intValue]; b.enabled = ![p[@"off"] boolValue];
            if (cancel) left = b; else right = b;
            continue;
        }
        // A name begins a section; so does what is not of the kind that stands before it: a list after the field, a button after a text.
        NSString *k = foot ? @"foot" : [shape isEqual:@"row"] ? @"row" : [shape isEqual:@"group"] ? nil : @"form";
        if (now.count > 0 && (k == nil || (kind != nil && ![k isEqual:kind]))) { [sections addObject:now]; now = [NSMutableArray array]; }
        [now addObject:p];
        kind = k ?: @"row";
    }
    if (now.count > 0) [sections addObject:now];
    self.navigationItem.leftBarButtonItem = left;
    self.navigationItem.rightBarButtonItem = right;

    // The same rows stay: a field that is drawn anew loses its keyboard and its place, and a code that ticks would jump.
    UITextField *typing = nil;
    for (UITextField *f in _fields.allValues) if (f.isFirstResponder) typing = f;
    BOOL rows = sections.count == _sections.count;
    for (NSUInteger s = 0; rows && s < sections.count; s++) {
        rows = sections[s].count == _sections[s].count;
        for (NSUInteger r = 0; rows && r < sections[s].count; r++) rows = [sections[s][r][@"shape"] isEqual:_sections[s][r][@"shape"]];
    }
    _sections = sections;
    if (!rows) { [self.tableView reloadData]; [self.tableView layoutIfNeeded]; if (typing.window != nil) [typing becomeFirstResponder]; return; }
    for (UITableViewCell *c in self.tableView.visibleCells) {
        NSIndexPath *at = [self.tableView indexPathForCell:c];
        if (at != nil) [self fill:c with:[self partAt:at]];
    }
}

// ------------------------------------------------------------- the rows

static BOOL named(NSArray<NSDictionary *> *section) { return [section.firstObject[@"shape"] isEqual:@"group"]; }
- (NSDictionary *)partAt:(NSIndexPath *)at { NSArray<NSDictionary *> *s = _sections[(NSUInteger)at.section]; return s[(NSUInteger)at.row + (named(s) ? 1 : 0)]; }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return (NSInteger)_sections.count; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { NSArray<NSDictionary *> *x = _sections[(NSUInteger)s]; return (NSInteger)x.count - (named(x) ? 1 : 0); }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { NSArray<NSDictionary *> *x = _sections[(NSUInteger)s]; return named(x) ? x.firstObject[@"text"] : nil; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)at {
    // Not used again for another part: what a cell showed may have been a password.
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    [self fill:c with:[self partAt:at]];
    return c;
}

static UIFont *font(NSDictionary *p) {
    NSString *s = p[@"size"];
    return [UIFont preferredFontForTextStyle:[s isEqual:@"caption"] ? UIFontTextStyleFootnote : [s isEqual:@"callout"] ? UIFontTextStyleCallout : [s isEqual:@"title"] ? UIFontTextStyleTitle3 : UIFontTextStyleBody];
}
static UIColor *tone(NSDictionary *p) {
    NSString *t = p[@"tone"];
    return [t isEqual:@"soft"] ? UIColor.secondaryLabelColor : [t isEqual:@"review"] ? caution ?: UIColor.systemOrangeColor : [t isEqual:@"error"] ? UIColor.systemRedColor : UIColor.labelColor;
}
static BOOL pressable(NSDictionary *p) { return [p[@"what"] intValue] != 0 && ![p[@"shape"] isEqual:@"field"] && ![p[@"off"] boolValue]; }

- (void)fill:(UITableViewCell *)c with:(NSDictionary *)p {
    NSString *shape = p[@"shape"], *text = p[@"text"], *two = p[@"two"], *sign = p[@"sign"];
    c.selectionStyle = pressable(p) ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
    c.accessoryView = nil;
    if ([shape isEqual:@"field"]) { [self field:p in:c]; return; }
    BOOL button = [shape isEqual:@"button"] || [shape isEqual:@"foot"], pair = [shape isEqual:@"pair"];
    UIListContentConfiguration *l = pair ? UIListContentConfiguration.valueCellConfiguration : UIListContentConfiguration.subtitleCellConfiguration;
    l.text = text; l.secondaryText = two;
    l.textProperties.font = font(p); l.textProperties.color = [p[@"off"] boolValue] ? UIColor.tertiaryLabelColor : button ? UIColor.tintColor : tone(p);
    l.secondaryTextProperties.color = UIColor.secondaryLabelColor;
    if ([shape isEqual:@"row"]) l.secondaryTextProperties.font = [UIFont preferredFontForTextStyle:UIFontTextStyleCaption1];
    c.accessibilityLabel = nil; c.accessibilityTraits = pressable(p) ? UIAccessibilityTraitButton : UIAccessibilityTraitStaticText;
    if ([shape isEqual:@"wait"]) {
        UIActivityIndicatorView *w = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
        [w startAnimating]; c.accessoryView = w;
    } else if ([p[@"clock"] boolValue]) {
        // A row used lately: `sign` is what VoiceOver says of its small clock.
        c.accessoryView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"clock.arrow.circlepath"]];
        c.accessibilityLabel = [@[ text ?: @"", two ?: @"", sign ?: @"" ] componentsJoinedByString:@", "];
    } else if (pair && sign.length > 0) c.accessoryView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:sign]];
    else if (sign.length > 0) l.image = [UIImage systemImageNamed:sign];
    c.contentConfiguration = l;
}

/// A field is kept from one turn to the next.
- (void)field:(NSDictionary *)p in:(UITableViewCell *)c {
    NSNumber *i = @([p[@"i"] unsignedLongLongValue]);
    NSString *kind = p[@"sign"];
    UITextField *f = _fields[i];
    if (f == nil) {
        f = [[UITextField alloc] init];
        f.delegate = self; f.tag = i.integerValue;
        f.autocorrectionType = UITextAutocorrectionTypeNo; f.autocapitalizationType = UITextAutocapitalizationTypeNone; f.spellCheckingType = UITextSpellCheckingTypeNo;
        f.smartQuotesType = UITextSmartQuotesTypeNo; f.smartDashesType = UITextSmartDashesTypeNo;
        f.clearButtonMode = UITextFieldViewModeWhileEditing; f.adjustsFontForContentSizeCategory = YES; f.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
        [f addTarget:self action:@selector(edited:) forControlEvents:UIControlEventEditingChanged];
        _fields[i] = f;
    }
    BOOL search = p[@"two"] != nil, url = search || [kind isEqual:@"url"];
    f.keyboardType = url ? UIKeyboardTypeURL : UIKeyboardTypeDefault;
    // On the Get field Return looks up, elsewhere it puts the keyboard away.
    f.returnKeyType = search ? UIReturnKeySearch : UIReturnKeyDone;
    // iOS's own "save a password" and suggestions have no business in here.
    f.textContentType = @"";
    BOOL secret = [kind isEqual:@"secret"];
    if (f.secureTextEntry != secret) f.secureTextEntry = secret;
    f.placeholder = p[@"text"]; f.accessibilityLabel = p[@"text"];
    NSString *value = p[@"value"] ?: @"";
    if (![f.text isEqual:value]) f.text = value;
    if (f.superview != c.contentView) {
        f.translatesAutoresizingMaskIntoConstraints = NO;
        [c.contentView addSubview:f];
        UILayoutGuide *m = c.contentView.layoutMarginsGuide;
        [NSLayoutConstraint activateConstraints:@[ [f.leadingAnchor constraintEqualToAnchor:m.leadingAnchor], [f.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
                                                   [f.topAnchor constraintEqualToAnchor:m.topAnchor], [f.bottomAnchor constraintEqualToAnchor:m.bottomAnchor], [f.heightAnchor constraintGreaterThanOrEqualToConstant:28] ]];
    }
    if (!search) return;
    UIButton *get = [c.accessoryView isKindOfClass:UIButton.class] ? (UIButton *)c.accessoryView : [UIButton buttonWithType:UIButtonTypeSystem];
    [get setTitle:p[@"two"] forState:UIControlStateNormal];
    get.enabled = ![p[@"off"] boolValue] && value.length > 0;
    if (c.accessoryView != get) { [get addTarget:self action:@selector(getPressed) forControlEvents:UIControlEventTouchUpInside]; }
    [get sizeToFit];
    c.accessoryView = get;
}

// ------------------------------------------------------------- the person

- (void)edited:(UITextField *)f { if (!_over) [self tell:FillType index:(uint64_t)f.tag text:f.text]; }
- (void)getPressed { [self.view endEditing:YES]; [self tell:FillSearch index:0 text:nil]; }
- (void)barPressed:(UIBarButtonItem *)b { [self.view endEditing:YES]; [self tell:(int32_t)b.tag index:0 text:nil]; }
- (BOOL)textFieldShouldReturn:(UITextField *)f {
    BOOL look = f.returnKeyType == UIReturnKeySearch && f.text.length > 0;
    [f resignFirstResponder];
    if (look) [self tell:FillSearch index:0 text:nil];
    return NO;
}
- (NSIndexPath *)tableView:(UITableView *)t willSelectRowAtIndexPath:(NSIndexPath *)at { return pressable([self partAt:at]) ? at : nil; }
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)at {
    [t deselectRowAtIndexPath:at animated:YES];
    NSDictionary *p = [self partAt:at];
    int32_t what = [p[@"what"] intValue];
    uint64_t i = [p[@"i"] unsignedLongLongValue];
    if (what == FillCopy) [self copyFieldAtIndex:i];
    [self tell:what index:i text:nil];
    // The site is there to be changed: the keyboard is up, and Get waits.
    if (what == FillChange) [_fields[@0] becomeFirstResponder];
}
/// Stays on this iPhone, and leaves the clipboard after a minute (Clipboard.swift).
- (void)copyFieldAtIndex:(uint64_t)i {
    uint8_t b[4096];
    int64_t n = vulti_sheet_value(_flow, i, b, sizeof b);
    if (n > 1 && n - 1 <= (int64_t)sizeof b) {
        NSString *s = [[NSString alloc] initWithBytes:b length:(NSUInteger)n - 1 encoding:NSUTF8StringEncoding];
        if (s != nil) [UIPasteboard.generalPasteboard setItems:@[ @{ @"public.utf8-plain-text": s } ] options:@{ UIPasteboardOptionExpirationDate: [NSDate dateWithTimeIntervalSinceNow:60], UIPasteboardOptionLocalOnly: @YES }];
    }
    memset_s(b, sizeof b, 0, sizeof b);
}
@end
