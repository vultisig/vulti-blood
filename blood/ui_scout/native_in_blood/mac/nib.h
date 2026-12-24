// What the shim's files share. Points are Blood's: from the top left of the
// window's content, y down. `host` is the handle Blood gives its window.
#import <AppKit/AppKit.h>
#include <stdint.h>

enum { NIB_FOCUS = 1, NIB_SUBMIT, NIB_CANCEL, NIB_MENU, NIB_RIGHT };
typedef struct { uint64_t host; uint32_t kind, id; float x, y; } NibEvent;

// In ui's Mac host (mac/shell_mac.m), not in its Blood signatures.
extern void *blood_mac_nswindow(uint64_t host);

NSWindow *nib_window(uint64_t host);
NSView *nib_canvas(NSWindow *w); // the view Blood draws in
void nib_push(NibEvent e);
NSMenuItem *nib_item(NSString *title, NSString *key, uint32_t id);
NSString *nib_text(const uint8_t *p, size_t n);
NSSecureTextField *nib_field(uint32_t slot);
