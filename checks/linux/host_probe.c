// A window of the toolkit's Linux host, told what to do line by line on its standard input: what a test needs to see of the
// clipboard, of files dropped on the window and of the idle time, with other programs of the desktop on the other side.
// Test words alone. Built and driven by host.py.
#include "ui_linux.h"

// ui_system.h, whose functions are the host's: only its numbers here.
enum { ACCEPT_FILES = 4, DROP_VERDICT = 5, NEXT_EVENT = 16, APPEARANCE = 17, DROP_PATHS = 18, IDLE_MS = 19 };
enum { DROP_OVER = 0, DROP_LEAVE = 1, DOWN = 4, UP = 5, KEY = 7, QUIT = 10 };
extern uint64_t blood_ui_system_set(uint64_t host, uint64_t key, const uint8_t *data, uint64_t len);
extern uint64_t blood_ui_system_get(uint64_t host, uint64_t key, uint8_t *out, uint64_t cap);
#include <poll.h>
#include <stdio.h>
#include <unistd.h>

uint64_t blood_linux_set_look(uint64_t bits);

#ifdef HOST_IMAGE
uint64_t blood_linux_clipboard_image(uint64_t host, uint8_t *out, uint64_t cap);
uint64_t blood_linux_clipboard_png(uint64_t host, uint8_t *out, uint64_t cap);

// Only report whether the bytes arrived intact, never clipboard contents.
static void check_image(uint64_t h, const char *hex) {
    uint8_t buf[1024], expected[1024];
    size_t len = strlen(hex) / 2u;
    if (len == 0u || len > sizeof buf) { puts("image bad fixture"); return; }
    for (size_t i = 0; i < len; ++i) {
        if (sscanf(hex + 2u * i, "%2hhx", &expected[i]) != 1) { puts("image bad hex"); return; }
    }
    uint64_t text_len = blood_ui_clipboard_read(h, NULL, 0);
    uint64_t small = blood_linux_clipboard_image(h, buf, len - 1u);
    uint64_t n = blood_linux_clipboard_image(h, buf, len);
    int same = n == len && memcmp(buf, expected, len) == 0;
    uint64_t png = blood_linux_clipboard_png(h, buf, sizeof buf);
    printf("image %d %llu %d %llu\n", small == 0 && text_len == 0, (unsigned long long)n, same, (unsigned long long)png);
}
#endif

int main(void) {
    setvbuf(stdout, NULL, _IOLBF, 0);
    uint64_t h = blood_ui_open(400u, 300u, (const uint8_t *)"probe", 5u, 0u);
    if (h == 0u) { puts("no window"); return 3; }
    QuadInst q[1];
    memset(q, 0, sizeof q);
    printf("open %s\n", getenv("WAYLAND_DISPLAY") ? "wayland" : "x11");
    char line[4096];
    size_t have = 0u;
    for (;;) {
        (void)blood_linux_present(h, q, 0u, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, 0u, 0u);
        HostEvent ev[32];
        uint64_t n = blood_ui_poll(h, 30u, ev, 32u);
        for (uint64_t i = 0u; i < n; i++) {
            if ((ev[i].kind == DOWN || ev[i].kind == UP) && ((ev[i].mods & UI_BUTTON_MASK) >> UI_BUTTON_SHIFT) == UI_BUTTON_RIGHT) {
                printf("right %s %d %d\n", ev[i].kind == DOWN ? "down" : "up", ev[i].a / 16, ev[i].b / 16);
            } else if (ev[i].kind == UI_EV_DROP) {
                uint32_t what = ev[i].mods & 3u, token = ev[i].mods >> 8;
                printf("drop %s %d %d\n", what == DROP_OVER ? "over" : what == DROP_LEAVE ? "leave" : "files", ev[i].a / 16, ev[i].b / 16);
                static uint8_t buf[(1u << 20)];
                uint64_t len = token ? blood_ui_system_get(h, DROP_PATHS | (uint64_t)token << 32, buf, sizeof buf) : 0u;
                for (uint64_t at = 0u; at + 4u <= len;) {
                    uint32_t m = (uint32_t)buf[at] | (uint32_t)buf[at + 1u] << 8 | (uint32_t)buf[at + 2u] << 16;
                    printf("path %.*s\n", (int)m, (const char *)buf + at + 4u);
                    at += 4u + m;
                }
            } else if (ev[i].kind == UI_EV_SYSTEM) puts("system");
            else if (ev[i].kind == KEY) printf("key %d %u\n", ev[i].a, ev[i].mods);
            else if (ev[i].kind == QUIT) { puts("quit"); return 0; }
        }
        struct pollfd p = { .fd = 0, .events = POLLIN };
        if (poll(&p, 1, 0) <= 0) continue;
        ssize_t got = read(0, line + have, sizeof line - 1u - have);
        if (got <= 0) break;
        have += (size_t)got;
        line[have] = 0;
        char *nl;
        while ((nl = strchr(line, '\n'))) {
            *nl = 0;
            uint8_t buf[256];
            unsigned long long ms = 0u;
            char text[256];
            if (sscanf(line, "secret %llu %255[^\n]", &ms, text) == 2) printf("secret %llu\n", (unsigned long long)blood_ui_clipboard_write_secret(h, (const uint8_t *)text, strlen(text), ms));
            else if (sscanf(line, "plain %255[^\n]", text) == 1) printf("plain %llu\n", (unsigned long long)blood_ui_clipboard_write(h, (const uint8_t *)text, strlen(text)));
#ifdef HOST_IMAGE
            else if (strcmp(line, "bitmap") == 0) {
                static uint8_t bmp[54u + 320u * 320u * 3u];
                uint64_t m = blood_ui_clipboard_read(h, NULL, 0);
                uint64_t len = blood_linux_clipboard_image(h, bmp, sizeof bmp);
                int good = !m && len == sizeof bmp && bmp[0] == 'B' && bmp[1] == 'M';
                for (size_t j = 54u; j < sizeof bmp; ++j) if (bmp[j] != (uint8_t)(j - 54u)) good = 0;
                printf("bitmap %d\n", good);
            }
            else if (strncmp(line, "image ", 6) == 0) check_image(h, line + 6);
#endif
            else if (strcmp(line, "forget") == 0) printf("forget %llu\n", (unsigned long long)blood_ui_clipboard_forget(h));
            else if (strcmp(line, "read") == 0) { uint64_t m = blood_ui_clipboard_read(h, buf, sizeof buf); printf("read %.*s\n", (int)m, (char *)buf); }
            else if (sscanf(line, "accept %llu", &ms) == 1) { uint8_t b = (uint8_t)ms; printf("accept %llu\n", (unsigned long long)blood_ui_system_set(h, ACCEPT_FILES, &b, 1u)); }
            else if (sscanf(line, "verdict %llu", &ms) == 1) { uint8_t b = (uint8_t)ms; printf("verdict %llu\n", (unsigned long long)blood_ui_system_set(h, DROP_VERDICT, &b, 1u)); }
            else if (strcmp(line, "idle") == 0) { uint64_t m = blood_ui_system_get(0u, IDLE_MS, buf, 4u); printf("idle %u\n", m == 4u ? (unsigned)(buf[0] | buf[1] << 8 | buf[2] << 16) : 0u); }
            else if (sscanf(line, "look %llu", &ms) == 1) { uint64_t r = blood_linux_set_look(ms); uint64_t m = blood_ui_system_get(0u, APPEARANCE, buf, 4u); printf("look %llu %d\n", (unsigned long long)r, m == 4u ? buf[0] : -1); }
            else if (strcmp(line, "next") == 0) { uint64_t m = blood_ui_system_get(0u, NEXT_EVENT, buf, sizeof buf); printf("next %llu %d\n", (unsigned long long)m, m ? buf[0] : 0); }
            else if (strcmp(line, "die") == 0) _exit(9);
            else printf("what? %s\n", line);
            size_t used = (size_t)(nl + 1 - line);
            memmove(line, nl + 1, have - used + 1u);
            have -= used;
        }
    }
    return 0;
}
