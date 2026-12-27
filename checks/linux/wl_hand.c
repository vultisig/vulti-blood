// A mouse for a Wayland compositor without one, by wlr's virtual pointer, told what to do line by line:
//   size W H | move X Y | down N | up N (1 left, 2 middle, 3 right) | wheel STEPS
// It lives as long as its standard input, so that a button can stay down over several moves. For tests.
#include <linux/input-event-codes.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
#include <wayland-client.h>
#include "virtual-pointer.h"
static struct zwlr_virtual_pointer_manager_v1 *mgr;
static struct wl_seat *seat;
static void global(void *d, struct wl_registry *r, uint32_t name, const char *iface, uint32_t ver) {
    (void)d; (void)ver;
    if (!strcmp(iface, zwlr_virtual_pointer_manager_v1_interface.name)) mgr = wl_registry_bind(r, name, &zwlr_virtual_pointer_manager_v1_interface, 1);
    if (!strcmp(iface, wl_seat_interface.name) && !seat) seat = wl_registry_bind(r, name, &wl_seat_interface, 1);
}
static void gone(void *d, struct wl_registry *r, uint32_t name) { (void)d; (void)r; (void)name; }
static uint32_t now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (uint32_t)(t.tv_sec * 1000 + t.tv_nsec / 1000000); }
int main(void) {
    struct wl_display *dpy = wl_display_connect(NULL);
    if (!dpy) return 2;
    static const struct wl_registry_listener l = { global, gone };
    wl_registry_add_listener(wl_display_get_registry(dpy), &l, NULL);
    wl_display_roundtrip(dpy);
    if (!mgr) return 3;
    struct zwlr_virtual_pointer_v1 *p = zwlr_virtual_pointer_manager_v1_create_virtual_pointer(mgr, seat);
    wl_display_roundtrip(dpy);
    setvbuf(stdout, NULL, _IOLBF, 0);
    puts("ready");
    unsigned w = 1200, h = 900;
    char line[200];
    while (fgets(line, sizeof line, stdin)) {
        int x, y;
        if (sscanf(line, "size %u %u", &w, &h) == 2) { puts("done"); continue; }
        if (sscanf(line, "move %d %d", &x, &y) == 2) zwlr_virtual_pointer_v1_motion_absolute(p, now(), (uint32_t)x, (uint32_t)y, w, h);
        else if (sscanf(line, "down %d", &x) == 1) zwlr_virtual_pointer_v1_button(p, now(), x == 3 ? BTN_RIGHT : x == 2 ? BTN_MIDDLE : BTN_LEFT, WL_POINTER_BUTTON_STATE_PRESSED);
        else if (sscanf(line, "up %d", &x) == 1) zwlr_virtual_pointer_v1_button(p, now(), x == 3 ? BTN_RIGHT : x == 2 ? BTN_MIDDLE : BTN_LEFT, WL_POINTER_BUTTON_STATE_RELEASED);
        else if (sscanf(line, "wheel %d", &x) == 1) { zwlr_virtual_pointer_v1_axis_source(p, WL_POINTER_AXIS_SOURCE_WHEEL); zwlr_virtual_pointer_v1_axis_discrete(p, now(), WL_POINTER_AXIS_VERTICAL_SCROLL, wl_fixed_from_int(x * 15), x); }
        zwlr_virtual_pointer_v1_frame(p);
        wl_display_roundtrip(dpy);
        puts("done");
    }
    return 0;
}
