// post PID MODE < text     posts the text on standard input as key events to that one program (CGEventPostToPid), like screens-mac/drv.m
// MODE: units (one event a UTF-16 unit, key code 0: drv.m's `type`), chars (one a composed character), all (one event for the whole text),
//       keys (the key that types it on the layout in use, with its text as the system sets it), cleartext: Cmd+A and Delete
#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>
static pid_t p;
static void ev(CGKeyCode k, CGEventFlags f, const UniChar *u, NSUInteger n) {
    for (int d = 1; d >= 0; d--) {
        CGEventRef e = CGEventCreateKeyboardEvent(NULL, k, d);
        CGEventSetFlags(e, f);
        if (u) CGEventKeyboardSetUnicodeString(e, n, u);
        CGEventPostToPid(p, e); CFRelease(e); usleep(12000);
    }
}
static bool key_for(UniChar c, int *code, bool *sh) {
    TISInputSourceRef src = TISCopyCurrentKeyboardLayoutInputSource();
    CFDataRef d = TISGetInputSourceProperty(src, kTISPropertyUnicodeKeyLayoutData); bool found = false;
    for (int s = 0; d && s < 2 && !found; s++) for (int k = 0; k < 64 && !found; k++) {
        UInt32 dead = 0; UniChar u[4]; UniCharCount n = 0;
        if (UCKeyTranslate((const UCKeyboardLayout *)(const void *)CFDataGetBytePtr(d), (UInt16)k, kUCKeyActionDown, s ? (shiftKey >> 8) & 0xFF : 0,
                LMGetKbdType(), kUCKeyTranslateNoDeadKeysMask, &dead, 4, &n, u) == noErr && n == 1 && u[0] == c) *code = k, *sh = s, found = true;
    }
    CFRelease(src); return found;
}
int main(int c, char **v) { @autoreleasepool {
    if (c != 3) return 2;
    p = atoi(v[1]); NSString *m = @(v[2]);
    if ([m isEqual:@"cleartext"]) { int k; bool s; if (key_for('a', &k, &s)) ev((CGKeyCode)k, kCGEventFlagMaskCommand, NULL, 0); ev(kVK_Delete, 0, NULL, 0); return 0; }
    if ([m hasPrefix:@"hex:"]) { for (NSString *h in [[m substringFromIndex:4] componentsSeparatedByString:@","]) { UniChar u = (UniChar)strtoul(h.UTF8String, NULL, 16); ev(0, 0, &u, 1); } printf("posted %s, a unit each\n", v[2]); return 0; }
    NSString *t = [[NSString alloc] initWithData:[NSFileHandle.fileHandleWithStandardInput readDataToEndOfFile] encoding:NSUTF8StringEncoding];
    if ([m isEqual:@"units"]) for (NSUInteger i = 0; i < t.length; i++) { UniChar u = [t characterAtIndex:i]; ev(0, 0, &u, 1); }
    else if ([m isEqual:@"chars"]) [t enumerateSubstringsInRange:NSMakeRange(0, t.length) options:NSStringEnumerationByComposedCharacterSequences usingBlock:^(NSString *s, NSRange r, NSRange e, BOOL *stop) {
        UniChar u[20]; [s getCharacters:u range:NSMakeRange(0, s.length)]; ev(0, 0, u, s.length); }];
    else if ([m isEqual:@"all"]) { UniChar u[64]; NSUInteger n = MIN(t.length, 64); [t getCharacters:u range:NSMakeRange(0, n)]; ev(0, 0, u, n); }
    else if ([m isEqual:@"keys"]) for (NSUInteger i = 0; i < t.length; i++) { int k; bool s; if (key_for([t characterAtIndex:i], &k, &s)) ev((CGKeyCode)k, s ? kCGEventFlagMaskShift : 0, NULL, 0); else puts("no key for one character"); }
    printf("posted as %s: %lu UTF-16 units\n", v[2], (unsigned long)t.length);
} return 0; }
