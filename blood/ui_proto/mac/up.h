// What the shim's files share. Points are Blood's: from the top left of the
// window's content, y down. `host` is the handle Blood gives its window.
#import <AppKit/AppKit.h>
#include <stdint.h>

enum { UP_FOCUS = 1, UP_SUBMIT, UP_CANCEL, UP_MENU, UP_RIGHT, UP_LOOK, UP_SHOT };
typedef struct { uint64_t host; uint32_t kind, id; float x, y; } UpEvent;

// In ui's Mac host (mac/shell_mac.m), not in its Blood signatures.
extern void *blood_mac_nswindow(uint64_t host);

NSWindow *up_window(uint64_t host);
NSView *up_canvas(NSWindow *w); // the view Blood draws in
void up_push(UpEvent e);
NSString *up_text(const uint8_t *p, size_t n);
NSSecureTextField *up_field(uint32_t slot);
