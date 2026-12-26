// look secure          whether any program holds secure keyboard input
// look board NAME      a private pasteboard: its types, and how long its text is (never the text)
// look put NAME        copies the word "mail" to it, as another program would
#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>
int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc == 2 && !strcmp(argv[1], "secure")) { puts(IsSecureEventInputEnabled() ? "secure input ON" : "secure input off"); return 0; }
        if (argc != 3) return 2;
        NSPasteboard *b = [NSPasteboard pasteboardWithName:@(argv[2])];
        if (!strcmp(argv[1], "put")) { [b clearContents]; [b setString:@"mail" forType:NSPasteboardTypeString]; return 0; }
        printf("board: %lu characters, types:", (unsigned long)[b stringForType:NSPasteboardTypeString].length);
        for (NSString *t in b.types) printf(" %s", [t hasPrefix:@"org.bloodlang.ui.secret."] ? "MARK" : t.UTF8String);
        puts("");
    }
    return 0;
}
