// A host made up for linux.sh loop: it takes the place of some of the toolkit's functions for a machine without a
// display. Keys go the way of the Mac's event pump, with the shell's own ui_key_hold.h and queue of committed texts:
// one a poll, turned into text by where the loop last said the focus is.
//
// THE RULE it holds the loop to. Any key can move the focus: Tab, Enter, a letter that fills a field or is a command.
//  1. Asking for events (poll) says: what you gave me is handled.
//  2. So before it asks again the loop has handled the key wholly (messages, draw, commit, routes) and has told the host
//     where the focus is now (set_ime_cursor), also when it shows no frame for that key.
//  3. While a focus is still moving (UiImeCursor.pad 1) the host hands over no key, and the loop has to finish the move.
// A loop may leave out frames while keys wait. It may not leave out any of this.
//
// KEYS     what is typed at once: \t Tab, \n Enter, * from here on (or no longer) for the secret field
// KEYS_TABS  Tabs before that, to bring the focus to its first field
#pragma once
#include "../ui_key_hold.h"
#include <stdio.h>
#include <stdlib.h>

enum { KEYS_MAX = 4096, SETTLE = 6 };
static const uint64_t FRAME_NS = 8333000u, TURN_NS = 300000u; // The host's time: a frame waits for the screen, a turn has its work.
static struct {
    uint8_t ch[KEYS_MAX]; bool secret[KEYS_MAX]; uint32_t n, at, first; // `first`: where the script begins
    UiKeyHold hold; UiImeCursor cursor; UiImeCommitQueue texts;
    uint64_t now, from, idle, shown, tick; bool link; uint32_t frames, wrong; bool open, told;
} kh = { .now = 1000000u };

static void kh_open(void) {
    if (kh.open) return;
    kh.open = true;
    const char *tabs = getenv("KEYS_TABS"), *k = getenv("KEYS");
    for (int i = tabs ? atoi(tabs) : 0; i > 0; i--) kh.ch[kh.n++] = '\t';
    kh.first = kh.n;
    for (bool s = false; k && *k && kh.n < KEYS_MAX; k++) {
        if (*k == '*') { s = !s; continue; }
        kh.ch[kh.n] = (uint8_t)*k; kh.secret[kh.n++] = s;
    }
}

static uint64_t kh_keys(HostEvent *ev);
static uint64_t kh_poll(HostEvent *ev, uint64_t cap) {
    if (cap < 2u) return 0u;
    kh.now += TURN_NS;
    uint64_t n = 0u;
    // The display link, while the loop's last frame asked for it: one tick a refresh, naming when the next frame is shown.
    if (kh.link && kh.now >= kh.tick + FRAME_NS) {
        kh.tick += (kh.now - kh.tick) / FRAME_NS * FRAME_NS;
        ev[n++] = (HostEvent){ .kind = 1u, .t_ns = kh.tick + FRAME_NS };
    }
    n += kh_keys(&ev[n]);
    // Nothing to give: the time goes on to the next tick, or a little.
    if (n == 0u) kh.now = kh.link ? kh.tick + FRAME_NS - TURN_NS : kh.now + 1000000u;
    return n;
}

static uint64_t kh_keys(HostEvent *ev) {
    ui_key_hold_turn(&kh.hold);
    ui_key_hold_asked(&kh.hold);
    // The Tabs before the script, and each end, get some quiet turns, as if a person had paused.
    bool pause = kh.at == kh.first || kh.at == kh.n;
    if (pause && kh.idle < SETTLE) { kh.idle++; return 0u; }
    if (kh.at == kh.n) {
        if (!kh.told) {
            kh.told = true;
            printf("host: %u keys, %u to the wrong kind of field, %u frames while keys waited, %llu ms\n", kh.n - kh.first, kh.wrong, kh.frames,
                (unsigned long long)((kh.now - kh.from) / 1000000u));
            fflush(stdout);
        }
        ev[0] = (HostEvent){ .kind = 10u, .mods = 1u, .t_ns = kh.now };
        return 1u;
    }
    if (ui_key_hold_on(&kh.hold)) return 0u;
    if (kh.at == kh.first) kh.from = kh.now;
    uint32_t i = kh.at++;
    kh.idle = 0u;
    uint8_t c = kh.ch[i];
    bool secure = kh.cursor.active == UI_IME_SECURE || ui_key_hold_blind(&kh.hold);
    HostEvent e = { .t_ns = kh.now };
    if (c < 32u) { e.kind = 7u; e.a = c == '\n' ? 13 : c; }
    else {
        if (secure != kh.secret[i]) kh.wrong++;
        if (kh.cursor.active == 0u && !secure) { e.kind = 8u; e.b = c; }
        else { e.kind = UI_EV_COMMIT; e.a = (int32_t)ui_ime_commit_queue_push(&kh.texts, &c, 1u); e.b = secure ? 0 : c; }
    }
    ui_key_hold_begin(&kh.hold);
    ui_key_hold_taken(&kh.hold, true);
    ev[0] = e;
    return 1u;
}

uint64_t blood_ui_capabilities(void) { return 16384u; } // CAP_IME
uint64_t blood_ui_now_ns(void) { return kh.now; }
uint64_t blood_ui_open(uint64_t w, uint64_t h, const uint8_t *title, uint64_t title_len, uint64_t kind) {
    (void)w; (void)h; (void)title; (void)title_len; (void)kind;
    static uint64_t next = 7u; // The first window has the keys; another one is only there.
    kh_open(); return next++;
}
uint64_t blood_ui_poll(uint64_t host, uint64_t wait_ms, HostEvent *ev, uint64_t cap) { (void)wait_ms; return host == 7u ? kh_poll(ev, cap) : 0u; }
uint64_t blood_ui_poll_live(uint64_t host, uint64_t wait_ms, HostEvent *ev, uint64_t cap, UiLiveEventFn on_live, uint64_t ctx) {
    (void)on_live; (void)ctx; return blood_ui_poll(host, wait_ms, ev, cap);
}
uint64_t blood_ui_present_frame(uint64_t host, const QuadInst *quads, uint64_t quad_count, const TriInst *tris, uint64_t tri_count, const IconRun *icons, uint64_t icon_count,
    const TextRun *runs, uint64_t run_count, const uint8_t *text_bytes, uint64_t text_len, const StrokeInst *strokes, uint64_t stroke_count, const ImageInst *images,
    uint64_t image_count, const ClipRect *clips, uint64_t clip_count, uint64_t flags, uint64_t sidebar_w_milli) {
    (void)quads; (void)quad_count; (void)tris; (void)tri_count; (void)icons; (void)icon_count; (void)runs; (void)run_count; (void)text_bytes; (void)text_len;
    (void)strokes; (void)stroke_count; (void)images; (void)image_count; (void)clips; (void)clip_count; (void)sidebar_w_milli;
    if (host != 7u) return 1u; // The other window has a display of its own.
    // One frame a refresh: a second one waits until the display has taken the first.
    if (kh.now < kh.shown + FRAME_NS) kh.now = kh.shown + FRAME_NS;
    kh.shown = kh.now;
    bool link = (flags & 1u) != 0u;
    if (link && !kh.link) kh.tick = kh.now;
    kh.link = link;
    if (kh.at > kh.first && kh.at < kh.n) kh.frames++;
    return 1u;
}
uint64_t blood_ui_set_ime_cursor(uint64_t host, const UiImeCursor *c, uint64_t n) {
    if (!c || n == 0u) return 0u;
    if (host != 7u) return 1u;
    kh.cursor = c[0];
    kh.hold.moving = c[0].pad != 0u;
    return 1u;
}
uint64_t blood_ui_ime_commit(uint64_t host, uint8_t *out, uint64_t cap) { (void)host; return ui_ime_commit_queue_pop(&kh.texts, out, cap); }
// How many keys wait, for a loop that wants to know. 35 is a number of this file's own until the toolkit has one.
uint64_t blood_ui_system_get(uint64_t host, uint64_t key, uint8_t *out, uint64_t cap) { (void)host; (void)out; (void)cap; return key == 35u ? kh.n - kh.at : 0u; }
