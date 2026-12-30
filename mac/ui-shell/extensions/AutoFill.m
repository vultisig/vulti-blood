// Vulti's AutoFill on the Mac with no Swift: the class of apple/MacAutoFill/CredentialProviderViewController.swift. It decides nothing: what is asked, looked
// up, shown and given back is Blood's (fill/fill_ext.blood over blood/ui_app/core/fill.blood, and the panel's words and order in core/fill_panel.blood).
// Here the system's questions become calls, the panel's parts the Mac's own controls, and an end the system's answer. It opens no vault.
//
// Every fill is after a Touch ID of its own, so nothing is ever given without the panel. Secrets are in Blood's memory, which is wiped, until the system's
// own objects need them as NSString and NSData: those cannot be wiped, as in the Swift.
#define __STDC_WANT_LIB_EXT1__ 1
#import <AppKit/AppKit.h>
#import <AuthenticationServices/AuthenticationServices.h>
#include "vulti_fill.h"

// app.fill.msg_of, vulti_fill_tell and vulti_fill_part.
enum { FillType = 1, FillSearch = 2, FillCancel = 8 };
enum { FillEnded = 1, FillWork = 2, FillWaits = 4 };
enum { EndCancel = 1, EndNoLogin, EndFailed, EndExists, EndPassword, EndCode, EndSignedIn, EndSaved };
static const CGFloat Wide = 380, High = 320, Margin = 16;

/// A part of the panel that is pressed: what it sends.
@interface VultiFillButton : NSButton
@property (nonatomic) int32_t what;
@property (nonatomic) uint64_t index;
@end
@implementation VultiFillButton
/// A row's two lines lie in it, and are not pressed themselves.
- (NSView *)hitTest:(NSPoint)p { return [super hitTest:p] != nil ? self : nil; }
@end

/// Rows from the top down.
@interface VultiFillList : NSStackView
@end
@implementation VultiFillList
- (BOOL)isFlipped { return YES; }
@end

@interface VultiAutoFill : ASCredentialProviderViewController <NSTextFieldDelegate>
@property (nonatomic) uint64_t flow;
@property (nonatomic) BOOL over;
@property (nonatomic, strong) NSTimer *timer, *beat;
@property (nonatomic, strong) NSData *shown;
@property (nonatomic, strong) NSTextField *field;
@property (nonatomic, strong) VultiFillButton *get;
@property (nonatomic) BOOL getOff;
@property (nonatomic, copy) NSString *rpId;
@property (nonatomic, copy) NSData *clientHash;
@end

@implementation VultiAutoFill

- (void)loadView {
    self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, Wide, High)];
    self.preferredContentSize = NSMakeSize(Wide, High);
}

- (void)dealloc {
    [_timer invalidate]; [_beat invalidate];
    if (_flow != 0) vulti_fill_close(_flow);
}

- (void)refuse:(ASExtensionErrorCode)code {
    self.over = YES;
    [self.timer invalidate]; [self.beat invalidate]; self.beat = nil;
    [self.extensionContext cancelRequestWithError:[NSError errorWithDomain:ASExtensionErrorDomain code:code userInfo:nil]];
}

// ------------------------------------------------------------- what the system asks

- (void)prepareCredentialListForServiceIdentifiers:(NSArray<ASCredentialServiceIdentifier *> *)ids {
    [self open:1 site:ids.firstObject.identifier rpId:nil user:nil handle:nil hash:nil keys:nil];
}

- (void)prepareOneTimeCodeCredentialListForServiceIdentifiers:(NSArray<ASCredentialServiceIdentifier *> *)ids {
    [self open:2 site:ids.firstObject.identifier rpId:nil user:nil handle:nil hash:nil keys:nil];
}

/// A sign-in that takes a passkey or a password.
- (void)prepareCredentialListForServiceIdentifiers:(NSArray<ASCredentialServiceIdentifier *> *)ids requestParameters:(ASPasskeyCredentialRequestParameters *)p {
    [self open:3 site:ids.firstObject.identifier ?: p.relyingPartyIdentifier rpId:p.relyingPartyIdentifier user:nil handle:nil hash:p.clientDataHash keys:p.allowedCredentials];
}

/// One that the system lists, which the person picked: a passkey is that one, for its site.
- (void)prepareInterfaceToProvideCredentialForRequest:(id<ASCredentialRequest>)request {
    if ([(id)request isKindOfClass:ASPasskeyCredentialRequest.class] && [(id)request.credentialIdentity isKindOfClass:ASPasskeyCredentialIdentity.class]) {
        ASPasskeyCredentialIdentity *key = (ASPasskeyCredentialIdentity *)request.credentialIdentity;
        [self open:4 site:nil rpId:key.relyingPartyIdentifier user:nil handle:nil hash:((ASPasskeyCredentialRequest *)request).clientDataHash keys:@[ key.credentialID ]];
        return;
    }
    [self open:request.type == ASCredentialRequestTypeOneTimeCode ? 2 : 1 site:request.credentialIdentity.serviceIdentifier.identifier rpId:nil user:nil handle:nil hash:nil keys:nil];
}

- (void)provideCredentialWithoutUserInteractionForRequest:(id<ASCredentialRequest>)request { [self refuse:ASExtensionErrorCodeUserInteractionRequired]; }
- (void)performPasskeyRegistrationWithoutUserInteractionIfPossible:(ASPasskeyCredentialRequest *)request { [self refuse:ASExtensionErrorCodeUserInteractionRequired]; }

- (void)prepareInterfaceForPasskeyRegistration:(id<ASCredentialRequest>)request {
    ASPasskeyCredentialRequest *r = [(id)request isKindOfClass:ASPasskeyCredentialRequest.class] ? (ASPasskeyCredentialRequest *)request : nil;
    ASPasskeyCredentialIdentity *key = [(id)r.credentialIdentity isKindOfClass:ASPasskeyCredentialIdentity.class] ? (ASPasskeyCredentialIdentity *)r.credentialIdentity : nil;
    if (key == nil || ![r.supportedAlgorithms containsObject:@(ASCOSEAlgorithmIdentifierES256)]) { [self refuse:ASExtensionErrorCodeFailed]; return; }
    NSMutableArray<NSData *> *had = [NSMutableArray array];
    for (ASAuthorizationPlatformPublicKeyCredentialDescriptor *d in r.excludedCredentials) [had addObject:d.credentialID];
    [self open:5 site:nil rpId:key.relyingPartyIdentifier user:key.userName handle:key.userHandle hash:r.clientDataHash keys:had];
}

// ------------------------------------------------------------- between the system and Blood

static const uint8_t *bytes(NSData *d) { return d.bytes; }
static NSData *utf8(NSString *s) { return [s dataUsingEncoding:NSUTF8StringEncoding] ?: [NSData data]; }
/// The colour of the vault in front, and what a warning is in; nil: macOS's own (`open`).
static NSColor *tint, *caution;
static NSColor *rgb(int64_t v) { return [NSColor colorWithSRGBRed:(CGFloat)(v >> 16 & 255) / 255 green:(CGFloat)(v >> 8 & 255) / 255 blue:(CGFloat)(v & 255) / 255 alpha:1]; }
static void tinted(NSData *folder) {
    int64_t both = vulti_fill_tint(folder.bytes, folder.length);
    tint = nil; caution = nil;
    if (both < 0) return;
    NSColor *light = rgb(both >> 24), *dark = rgb(both);
    tint = [NSColor colorWithName:nil dynamicProvider:^NSColor *(NSAppearance *a) {
        return [[a bestMatchFromAppearancesWithNames:@[ NSAppearanceNameAqua, NSAppearanceNameDarkAqua ]] isEqual:NSAppearanceNameDarkAqua] ? dark : light;
    }];
    if (both >> 48 & 1) caution = tint;
}

- (void)open:(int32_t)kind site:(NSString *)site rpId:(NSString *)rpId user:(NSString *)user handle:(NSData *)handle hash:(NSData *)hash keys:(NSArray<NSData *> *)keys {
    if (self.flow != 0) { vulti_fill_close(self.flow); self.flow = 0; }
    [self.timer invalidate]; [self.beat invalidate]; self.beat = nil;
    self.over = NO;
    self.rpId = rpId; self.clientHash = hash; self.shown = nil;
    NSMutableData *list = [NSMutableData data];
    for (NSData *k in keys) { uint32_t n = NSSwapHostIntToLittle((uint32_t)k.length); [list appendBytes:&n length:4]; [list appendData:k]; }
    // The group's folder: this extension has no other place, and no vault without it.
    NSString *group = [NSBundle.mainBundle objectForInfoDictionaryKey:@"VultiAppGroup"];
    NSString *folder = group == nil ? nil : [NSFileManager.defaultManager containerURLForSecurityApplicationGroupIdentifier:group].path;
    char tongue[16] = {0};
    NSData *wanted = utf8([NSLocale.preferredLanguages componentsJoinedByString:@"\n"]);
    if (vulti_fill_language(wanted.bytes, wanted.length, (uint8_t *)tongue, sizeof tongue - 1) <= 0) strlcpy(tongue, "en", sizeof tongue);
    NSURL *table = [NSBundle.mainBundle URLForResource:@(tongue) withExtension:@"json" subdirectory:@"words"];
    NSData *words = table == nil ? nil : [NSData dataWithContentsOfURL:table];
    // Without tables of its own it has those of the app round it, <app>/Contents/PlugIns/<this>.appex: English in a file, the others in one pack, which
    // Blood opens too. Where none can be read the panel is in English.
    for (NSString *at in words != nil ? @[] : @[ [NSString stringWithFormat:@"Resources/words/%s.json", tongue], @"Resources/words.pack" ])
        if (words == nil) words = [NSData dataWithContentsOfURL:[NSBundle.mainBundle.bundleURL.URLByDeletingLastPathComponent.URLByDeletingLastPathComponent URLByAppendingPathComponent:at]];
    NSData *s = utf8(site), *r = utf8(rpId), *u = utf8(user), *f = utf8(folder);
    tinted(f);
    self.flow = vulti_fill_open(kind, bytes(s), s.length, bytes(r), r.length, bytes(u), u.length, bytes(handle), handle.length, bytes(hash), hash.length, bytes(list), list.length,
                                bytes(f), f.length, (const uint8_t *)tongue, strlen(tongue), bytes(words), words.length);
    if (self.flow == 0) { [self refuse:ASExtensionErrorCodeFailed]; return; }
    [self tell:0 index:0 text:nil];
}

/// 0: a turn.
- (void)tell:(int32_t)what index:(uint64_t)i text:(NSString *)text {
    if (self.over) return;
    NSData *t = utf8(text);
    [self went:vulti_fill_tell(self.flow, what, i, bytes(t), t.length)];
}

/// What there is to do after each call. 0 or less: Blood trapped, or the flow is gone, and there is nothing to show any more.
- (void)went:(int64_t)state {
    if (self.over) return;
    if (state <= 0) { [self refuse:ASExtensionErrorCodeFailed]; return; }
    if (state & FillEnded) { [self give]; return; }
    if (state & FillWork) {
        uint64_t work = vulti_fill_work(self.flow), flow = self.flow;
        // The person is asked in there, and it waits for them. This class stays for as long.
        __weak VultiAutoFill *me = self;
        [self.beat invalidate];
        self.beat = [NSTimer scheduledTimerWithTimeInterval:30 repeats:YES block:^(NSTimer *t) { if (me == nil) [t invalidate]; else [me tell:0 index:0 text:nil]; }];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            uint64_t got = vulti_fill_run(work);
            dispatch_async(dispatch_get_main_queue(), ^{
                // Over, or another question meanwhile: nobody's.
                if (self.over || self.flow != flow) { vulti_fill_forget(got); return; }
                [self.beat invalidate]; self.beat = nil;
                [self went:vulti_fill_land(flow, got)];
            });
        });
    }
    if (!(state & FillWaits)) { [self.timer invalidate]; self.timer = nil; }
    else if (self.timer == nil) {
        __weak VultiAutoFill *me = self;
        self.timer = [NSTimer scheduledTimerWithTimeInterval:0.4 repeats:YES block:^(NSTimer *t) { if (me == nil) [t invalidate]; else [me tell:0 index:0 text:nil]; }];
    }
    [self show];
}

/// Part `n` of an end; nil: there is none.
static NSData *part(uint64_t end, uint64_t n) {
    int64_t size = vulti_fill_part(end, n, NULL, 0);
    if (size < 1) return nil;
    NSMutableData *d = [NSMutableData dataWithLength:(NSUInteger)size - 1];
    if (size > 1 && vulti_fill_part(end, n, d.mutableBytes, d.length) != size) return nil;
    return d;
}
static NSString *words(uint64_t end, uint64_t n) {
    NSData *d = part(end, n);
    NSString *s = d == nil ? nil : [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
    if (d.length > 0) memset_s(((NSMutableData *)d).mutableBytes, d.length, 0, d.length);
    return s;
}

- (void)give {
    self.over = YES;
    [self.timer invalidate]; [self.beat invalidate]; self.beat = nil;
    uint64_t end = vulti_fill_end(self.flow);
    ASCredentialProviderExtensionContext *context = self.extensionContext;
    NSString *rpId = self.rpId; NSData *hash = self.clientHash;
    // Listed first: macOS may end this process as soon as the request is completed.
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        vulti_fill_listed(end);
        dispatch_async(dispatch_get_main_queue(), ^{
            int64_t kind = vulti_fill_part(end, 0, NULL, 0);
            ASExtensionErrorCode no = ASExtensionErrorCodeFailed;
            BOOL given = NO;
            if (kind == EndPassword) {
                NSString *user = words(end, 1), *password = words(end, 2);
                if (user != nil && password != nil) { given = YES; [context completeRequestWithSelectedCredential:[ASPasswordCredential credentialWithUser:user password:password] completionHandler:nil]; }
            } else if (kind == EndCode) {
                NSString *code = words(end, 1);
                if (code != nil) { given = YES; [context completeOneTimeCodeRequestWithSelectedCredential:[ASOneTimeCodeCredential credentialWithCode:code] completionHandler:nil]; }
            } else if (kind == EndSignedIn) {
                NSData *key = part(end, 1), *handle = part(end, 2), *data = part(end, 3), *signature = part(end, 4);
                if (key != nil && handle != nil && data != nil && signature != nil && hash != nil) {
                    given = YES;
                    [context completeAssertionRequestWithSelectedPasskeyCredential:[ASPasskeyAssertionCredential credentialWithUserHandle:handle relyingParty:rpId signature:signature clientDataHash:hash
                                                                                                                       authenticatorData:data credentialID:key] completionHandler:nil];
                }
            } else if (kind == EndSaved) {
                NSData *key = part(end, 1), *attestation = part(end, 2);
                if (key != nil && attestation != nil && hash != nil) {
                    given = YES;
                    [context completeRegistrationRequestWithSelectedPasskeyCredential:[ASPasskeyRegistrationCredential credentialWithRelyingParty:rpId clientDataHash:hash credentialID:key
                                                                                                                                 attestationObject:attestation] completionHandler:nil];
                }
            } else if (kind == EndCancel) no = ASExtensionErrorCodeUserCanceled;
            else if (kind == EndNoLogin) no = ASExtensionErrorCodeCredentialIdentityNotFound;
            else if (kind == EndExists) no = ASExtensionErrorCodeMatchedExcludedCredential;
            vulti_fill_forget(end);
            if (!given) [context cancelRequestWithError:[NSError errorWithDomain:ASExtensionErrorDomain code:no userInfo:nil]];
        });
    });
}

// ------------------------------------------------------------- the panel

- (void)pressed:(VultiFillButton *)b { [self tell:b.what index:b.index text:nil]; }
- (void)entered:(id)sender { if (!self.getOff && self.field.stringValue.length > 0) [self tell:FillSearch index:0 text:nil]; }
- (void)controlTextDidChange:(NSNotification *)n {
    self.get.enabled = !self.getOff && self.field.stringValue.length > 0;
    // Not drawn anew: what stands in the field is there already, and the place in it stays.
    NSData *t = utf8(self.field.stringValue);
    if (!self.over && vulti_fill_tell(self.flow, FillType, 0, bytes(t), t.length) <= 0) [self refuse:ASExtensionErrorCodeFailed];
}
/// Escape, where no button took it: in the field too.
- (void)cancelOperation:(id)sender { [self tell:FillCancel index:0 text:nil]; }

static NSColor *tone(NSDictionary *p) {
    NSString *t = p[@"tone"];
    return [t isEqual:@"soft"] ? NSColor.secondaryLabelColor : [t isEqual:@"review"] ? caution ?: NSColor.systemOrangeColor : [t isEqual:@"error"] ? NSColor.systemRedColor : NSColor.labelColor;
}
static NSFont *font(NSDictionary *p) {
    NSString *s = p[@"size"];
    NSFontTextStyle style = [s isEqual:@"caption"] ? NSFontTextStyleCaption1 : [s isEqual:@"callout"] ? NSFontTextStyleCallout : [s isEqual:@"title"] ? NSFontTextStyleTitle3 : NSFontTextStyleBody;
    NSFont *f = [NSFont preferredFontForTextStyle:style options:@{}];
    return [s isEqual:@"title"] ? [NSFont systemFontOfSize:f.pointSize weight:NSFontWeightSemibold] : f;
}
static NSTextField *line(NSString *text, NSFont *f, NSColor *c) {
    NSTextField *t = [NSTextField labelWithString:text];
    t.font = f; t.textColor = c; t.lineBreakMode = NSLineBreakByTruncatingTail;
    [t setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    return t;
}
static NSTextField *block(NSString *text, NSFont *f, NSColor *c, CGFloat width) {
    NSTextField *t = [NSTextField wrappingLabelWithString:text];
    t.font = f; t.textColor = c; t.selectable = NO; t.preferredMaxLayoutWidth = width;
    return t;
}
/// `said`: what VoiceOver says of it; nil: nothing, since the words beside it do.
static NSImageView *sign(NSString *name, NSFont *f, NSColor *c, NSString *said) {
    NSImage *i = [[NSImage imageWithSystemSymbolName:name accessibilityDescription:said] imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:f.pointSize weight:NSFontWeightRegular]];
    NSImageView *v = [NSImageView imageViewWithImage:i ?: [[NSImage alloc] init]];
    v.contentTintColor = c; v.accessibilityElement = said != nil;
    [v setContentHuggingPriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];
    return v;
}
static NSStackView *row(NSArray<NSView *> *views, CGFloat gap) {
    NSStackView *s = [NSStackView stackViewWithViews:views];
    s.orientation = NSUserInterfaceLayoutOrientationHorizontal; s.alignment = NSLayoutAttributeCenterY; s.spacing = gap;
    return s;
}
static NSProgressIndicator *spinner(void) {
    NSProgressIndicator *w = [[NSProgressIndicator alloc] init];
    w.style = NSProgressIndicatorStyleSpinning; w.controlSize = NSControlSizeSmall; w.displayedWhenStopped = NO;
    [w startAnimation:nil];
    return w;
}
static void across(NSView *v, NSView *in) { [v.widthAnchor constraintEqualToAnchor:in.widthAnchor].active = YES; }

- (VultiFillButton *)button:(NSDictionary *)p title:(NSString *)title {
    VultiFillButton *b = [VultiFillButton buttonWithTitle:title target:self action:@selector(pressed:)];
    b.what = [p[@"what"] intValue]; b.index = [p[@"i"] unsignedLongLongValue]; b.enabled = ![p[@"off"] boolValue];
    return b;
}

/// Two lines that are pressed as one.
- (NSView *)rowFor:(NSDictionary *)p {
    VultiFillButton *b = [self button:p title:@""];
    b.bordered = NO; b.imagePosition = NSNoImage;
    NSFont *small = [NSFont preferredFontForTextStyle:NSFontTextStyleCaption1 options:@{}];
    NSMutableArray<NSView *> *first = [NSMutableArray arrayWithObject:line(p[@"text"], font(p), NSColor.labelColor)];
    if ([p[@"clock"] boolValue]) [first addObject:sign(@"clock.arrow.circlepath", small, tint ?: NSColor.controlAccentColor, nil)];
    NSStackView *both = [NSStackView stackViewWithViews:@[ row(first, 6), line(p[@"two"], small, NSColor.secondaryLabelColor) ]];
    both.orientation = NSUserInterfaceLayoutOrientationVertical; both.alignment = NSLayoutAttributeLeading; both.spacing = 1;
    both.translatesAutoresizingMaskIntoConstraints = NO; both.accessibilityElement = NO;
    [b addSubview:both];
    [NSLayoutConstraint activateConstraints:@[
        [both.leadingAnchor constraintEqualToAnchor:b.leadingAnchor constant:8], [both.trailingAnchor constraintLessThanOrEqualToAnchor:b.trailingAnchor constant:-8],
        [both.centerYAnchor constraintEqualToAnchor:b.centerYAnchor], [b.heightAnchor constraintEqualToConstant:40],
    ]];
    // One thing to VoiceOver and to the keyboard: its name, its site, and that it was used lately.
    b.accessibilityLabel = p[@"sign"] == nil ? [NSString stringWithFormat:@"%@, %@", p[@"text"], p[@"two"]] : [NSString stringWithFormat:@"%@, %@, %@", p[@"text"], p[@"two"], p[@"sign"]];
    return b;
}

- (NSView *)viewFor:(NSDictionary *)p width:(CGFloat)width {
    NSString *shape = p[@"shape"], *text = p[@"text"];
    if ([shape isEqual:@"head"]) {
        NSFont *f = p[@"size"] != nil ? font(p) : [NSFont preferredFontForTextStyle:NSFontTextStyleHeadline options:@{}];
        NSTextField *t = p[@"sign"] != nil ? line(text, f, NSColor.labelColor) : block(text, f, NSColor.labelColor, width);
        return p[@"sign"] != nil ? row(@[ sign(p[@"sign"], f, tint ?: NSColor.systemBlueColor, nil), t ], 8) : t;
    }
    if ([shape isEqual:@"field"]) {
        // Kept from one turn to the next, or typing would lose its place.
        if (self.field == nil) {
            self.field = [NSTextField textFieldWithString:@""];
            self.field.bezelStyle = NSTextFieldRoundedBezel; self.field.automaticTextCompletionEnabled = NO;
            self.field.delegate = self; self.field.target = self; self.field.action = @selector(entered:);
            ((NSTextFieldCell *)self.field.cell).sendsActionOnEndEditing = NO;
        }
        self.field.placeholderString = text;
        // The site the system named stands in it at first. What is typed is there already.
        NSString *value = p[@"value"] ?: @"";
        if (![self.field.stringValue isEqual:value]) self.field.stringValue = value;
        self.getOff = [p[@"off"] boolValue];
        self.get = [self button:p title:p[@"two"]];
        self.get.enabled = !self.getOff && self.field.stringValue.length > 0;
        [self.get setContentHuggingPriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];
        return row(@[ self.field, self.get ], 8);
    }
    if ([shape isEqual:@"row"]) return [self rowFor:p];
    if ([shape isEqual:@"group"]) {
        NSFont *f = [NSFont systemFontOfSize:[NSFont preferredFontForTextStyle:NSFontTextStyleCaption1 options:@{}].pointSize weight:NSFontWeightSemibold];
        NSTextField *t = line(text, f, NSColor.secondaryLabelColor);
        return [p[@"clock"] boolValue] ? row(@[ sign(@"clock.arrow.circlepath", f, NSColor.secondaryLabelColor, nil), t ], 4) : t;
    }
    if ([shape isEqual:@"pair"]) {
        NSTextField *name = line(text, font(p), NSColor.labelColor);
        [name setContentCompressionResistancePriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];
        return row(@[ name, line(p[@"two"], font(p), NSColor.secondaryLabelColor) ], 10);
    }
    if ([shape isEqual:@"step"]) return row(@[ sign(p[@"sign"], font(p), NSColor.labelColor, nil), block(text, font(p), tone(p), width - 24) ], 6);
    if ([shape isEqual:@"wait"]) return text.length == 0 ? spinner() : row(@[ spinner(), block(text, font(p), tone(p), width - 24) ], 8);
    if ([shape isEqual:@"button"]) return [self button:p title:text];
    return block(text ?: @"", font(p), tone(p), width);
}

- (void)show {
    int64_t n = vulti_fill_panel(self.flow, NULL, 0);
    if (n <= 0) { [self refuse:ASExtensionErrorCodeFailed]; return; }
    NSMutableData *d = [NSMutableData dataWithLength:(NSUInteger)n];
    vulti_fill_panel(self.flow, d.mutableBytes, d.length);
    // Asked every 400 ms while it waits: drawn anew only when something is another.
    if ([d isEqual:self.shown]) return;
    self.shown = d;
    NSArray<NSDictionary *> *parts = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
    if (![parts isKindOfClass:NSArray.class]) { [self refuse:ASExtensionErrorCodeFailed]; return; }
    BOOL typing = self.field.currentEditor != nil;
    NSRange at = typing ? self.field.currentEditor.selectedRange : NSMakeRange(0, 0);

    CGFloat width = Wide - 2 * Margin;
    NSMutableArray<NSView *> *top = [NSMutableArray array], *rows = [NSMutableArray array], *foot = [NSMutableArray array];
    NSView *gap = [[NSView alloc] init];
    [gap setContentHuggingPriority:1 forOrientation:NSLayoutConstraintOrientationHorizontal];
    BOOL sent = NO;
    for (NSDictionary *p in parts) {
        NSString *shape = p[@"shape"];
        if ([shape isEqual:@"foot"]) {
            VultiFillButton *b = [self button:p title:p[@"text"]];
            // Cancel has Escape everywhere, and what stands after it Return. What stands before it is at the left.
            if (b.what == FillCancel) { b.keyEquivalent = @"\e"; [foot addObject:gap]; sent = YES; } else if (sent) b.keyEquivalent = @"\r";
            [foot addObject:b];
        } else if ([shape isEqual:@"row"] || [shape isEqual:@"group"]) [rows addObject:[self viewFor:p width:width]];
        else [top addObject:[self viewFor:p width:width]];
    }
    NSStackView *all = [NSStackView stackViewWithViews:top];
    all.orientation = NSUserInterfaceLayoutOrientationVertical; all.alignment = NSLayoutAttributeLeading; all.spacing = 12;
    all.translatesAutoresizingMaskIntoConstraints = NO;
    if (rows.count > 0) {
        VultiFillList *list = [VultiFillList stackViewWithViews:rows];
        list.orientation = NSUserInterfaceLayoutOrientationVertical; list.alignment = NSLayoutAttributeLeading; list.spacing = 2;
        list.translatesAutoresizingMaskIntoConstraints = NO;
        for (NSView *v in rows) if ([v isKindOfClass:VultiFillButton.class]) across(v, list);
        NSScrollView *scroll = [[NSScrollView alloc] init];
        scroll.hasVerticalScroller = YES; scroll.borderType = NSNoBorder; scroll.drawsBackground = NO; scroll.documentView = list;
        [all addArrangedSubview:scroll];
        across(scroll, all);
        [NSLayoutConstraint activateConstraints:@[
            [list.topAnchor constraintEqualToAnchor:scroll.contentView.topAnchor], [list.leadingAnchor constraintEqualToAnchor:scroll.contentView.leadingAnchor],
            [list.widthAnchor constraintEqualToAnchor:scroll.contentView.widthAnchor],
        ]];
        [scroll setContentHuggingPriority:1 forOrientation:NSLayoutConstraintOrientationVertical];
        // It gives way before the words over it do.
        [scroll setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationVertical];
    }
    NSStackView *last = row(foot, 8);
    last.translatesAutoresizingMaskIntoConstraints = NO;
    for (NSView *v in self.view.subviews.copy) [v removeFromSuperview];
    [self.view addSubview:all];
    [self.view addSubview:last];
    for (NSView *v in top) if ([v isKindOfClass:NSStackView.class]) across(v, all);
    NSLayoutConstraint *down = rows.count > 0 ? [all.bottomAnchor constraintEqualToAnchor:last.topAnchor constant:-12] : [all.bottomAnchor constraintLessThanOrEqualToAnchor:last.topAnchor constant:-12];
    [NSLayoutConstraint activateConstraints:@[
        [all.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:Margin], [all.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:Margin],
        [all.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-Margin], down,
        [last.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:Margin], [last.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-Margin],
        [last.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor constant:-Margin],
    ]];
    if (typing && self.field.window != nil) {
        [self.field.window makeFirstResponder:self.field];
        if (NSMaxRange(at) <= self.field.stringValue.length) self.field.currentEditor.selectedRange = at;
    }
}
@end
