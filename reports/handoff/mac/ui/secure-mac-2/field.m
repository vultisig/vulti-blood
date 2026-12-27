// field: a window with an NSTextField (Name) and an NSSecureTextField (Password), the second focused. Commands on standard input:
//   len          what the secure field holds: characters, UTF-8 bytes, UTF-16 units; whether it is the expected text; never the text
//   mask HEX     the expected text, each byte xor 0x55
#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>
static NSString *want = @"";
int main(void) { @autoreleasepool {
    alarm(90);
    [NSApplication sharedApplication]; NSApp.activationPolicy = NSApplicationActivationPolicyRegular;
    NSMenu *bar = [NSMenu new], *edit = [[NSMenu alloc] initWithTitle:@"Edit"]; NSMenuItem *i = [NSMenuItem new]; i.submenu = edit; [bar addItem:[NSMenuItem new]]; [bar addItem:i];
    [edit addItemWithTitle:@"Select All" action:@selector(selectAll:) keyEquivalent:@"a"]; NSApp.mainMenu = bar;
    NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(300, 400, 360, 120) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
    w.title = @"NSSecureTextField test";
    NSTextField *n = [[NSTextField alloc] initWithFrame:NSMakeRect(20, 70, 320, 24)]; NSSecureTextField *s = [[NSSecureTextField alloc] initWithFrame:NSMakeRect(20, 30, 320, 24)];
    [w.contentView addSubview:n]; [w.contentView addSubview:s];
    [w makeKeyAndOrderFront:nil]; [NSApp activateIgnoringOtherApps:YES]; [w makeFirstResponder:s];
    static dispatch_source_t in; static NSMutableData *part; part = [NSMutableData new];
    in = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_event_handler(in, ^{
        char b[1024]; ssize_t r = read(0, b, sizeof b); if (r <= 0) { exit(0); }
        for (ssize_t k = 0; k < r; k++) { if (b[k] != '\n') { [part appendBytes:b + k length:1]; continue; }
            NSString *l = [[NSString alloc] initWithData:part encoding:NSUTF8StringEncoding]; part.length = 0;
            if ([l hasPrefix:@"mask "]) { NSMutableData *d = [NSMutableData new]; for (NSUInteger j = 5; j + 1 < l.length; j += 2) { uint8_t x = (uint8_t)strtoul([l substringWithRange:NSMakeRange(j, 2)].UTF8String, NULL, 16) ^ 0x55; [d appendBytes:&x length:1]; } want = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding]; }
            else if ([l isEqual:@"len"]) { NSString *v = s.currentEditor ? [(NSTextView *)s.currentEditor string] : s.stringValue; v = s.stringValue; __block NSUInteger ch = 0;
                [v enumerateSubstringsInRange:NSMakeRange(0, v.length) options:NSStringEnumerationByComposedCharacterSequences usingBlock:^(NSString *q, NSRange a, NSRange e, BOOL *stop) { ch++; }];
                printf("holds %lu characters, %lu bytes, %lu UTF-16 units; as expected: %s; key window %s, secure input %s\n", (unsigned long)ch, (unsigned long)[v lengthOfBytesUsingEncoding:NSUTF8StringEncoding], (unsigned long)v.length, [v isEqual:want] ? "yes" : "NO", w.isKeyWindow ? "yes" : "no", IsSecureEventInputEnabled() ? "ON" : "off"); fflush(stdout); }
        }
    });
    dispatch_resume(in);
    [NSApp run];
} return 0; }
