// The program of the probe's bundle: a vault of made-up logins for the AutoFill extension to look in, and its end. TEST VALUES ALONE.
//   make    in the app group's folder that the bundle names, under this Mac's quick key: Touch ID once. Nothing is done where a vault is already.
//   clean   takes away what `make` made, and nothing else
#import <AppKit/AppKit.h>
#include <stdio.h>
#include "vulti_fill.h"

int main(int argc, char **argv) {
    @autoreleasepool {
        BOOL make = argc == 2 && strcmp(argv[1], "make") == 0, clean = argc == 2 && strcmp(argv[1], "clean") == 0;
        if (!make && !clean) { fprintf(stderr, "make or clean\n"); return 2; }
        NSString *group = [NSBundle.mainBundle objectForInfoDictionaryKey:@"VultiAppGroup"];
        // The experiment's own group, whatever the bundle says.
        if (![group hasSuffix:@".org.vulti.blood.shared"]) { fprintf(stderr, "the bundle names no group of the experiment: no\n"); return 1; }
        NSData *folder = [[NSFileManager.defaultManager containerURLForSecurityApplicationGroupIdentifier:group].path dataUsingEncoding:NSUTF8StringEncoding];
        int64_t n = make ? vulti_fill_stock(folder.bytes, folder.length) : vulti_fill_unstock(folder.bytes, folder.length);
        const char *why = n == 8 ? "yes" : n == -1 ? "no: this program has no folder of the group" : n == -2 ? (make ? "no: something is there already, and nothing was done" : "no: nothing here was made by this program")
                        : n == -3 ? "no: the keychain gave no quick key" : n == -4 ? "no: Touch ID was refused; run clean" : "no: it did not work; run clean";
        fprintf(stderr, "%s: %s\n", make ? "a vault of made-up logins is there" : "it is gone", why);
        return n == 8 ? 0 : 1;
    }
}
