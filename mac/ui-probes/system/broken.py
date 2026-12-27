#!/usr/bin/env python3
"""Breaks a copy of pkg/ui in one place at a time and expects the tests to notice.
broken.py <worktree of vultisig/blood at vulti/ui-system, which is changed and put back> [name]"""
import subprocess, sys, pathlib
root = pathlib.Path(sys.argv[1]); only = sys.argv[2:] 
U, A = "pkg/ui/system_tests.blood", "pkg/ui/app/system_tests.blood"
H = "pkg/ui/system_host_tests.blood"
K, T, CT = "pkg/ui/countdown_tests.blood", "pkg/ui/app/typing_tests.blood", "pkg/ui/caret_tests.blood"
AL = "pkg/ui/alert_tests.blood"
FG, W2 = "pkg/ui/fade_exit_ghost_tests.blood", "pkg/ui/wave_b2_tests.blood"
R = "pkg/ui/secret_residue_tests.blood" # searches the memory of the process
# Not here: dropping input_owner_live in start_files_leave. Nothing changes for the app, since a view
# that is gone cannot answer; the check only saves a draw.
CASES = [ # name, file, old, new, tests that must fail
 ("older menu's choice accepted", "pkg/ui/app/system.blood", "menu == ui.engine.SYS_MENU_BAR && rev == r.system.bar_rev && r", "menu == ui.engine.SYS_MENU_BAR && r", [A]),
 ("pop-up uses today's messages", "pkg/ui/app/system.blood", ".Some(r.system.popup_msgs[at].clone())\n", ".Some(r.sh.msgs[r.sh.system.popup.msgs[at]].clone())\n", [A]),
 ("pop-up: `closed` choosable as an item", "pkg/ui/app/system.blood", "at + 1u64 < r.system.popup_msgs.len()", "at < r.system.popup_msgs.len()", [A]),
 ("abandoned turn loses its event", "pkg/ui/app/system.blood", "        s.queue.push(move e)\n        let i =", "        let _ = e\n        let i =", [A]),
 ("unchanged menu sent again", "pkg/ui/app/system.blood", "if !last.is_empty() && bytes_eq(last.view_of(), body.view_of()) { return false }", "", [A]),
 ("item titles without their length", "pkg/ui/app/system.blood", "    ui.engine.sys_put_str(mut m.bytes, how.symbol)\n", "", [A]),
 ("files: left view not told", "pkg/ui/step.blood", "        w.eph.files_left = .Some(old)\n", "", [U]),
 ("files: Pass keeps them from the view below", "pkg/ui/step.blood", "if st is .Some(ev) { return offer_files(mut d, mut w, ev, below) }", "", [U]),
 ("files: hover stays after the drop", "pkg/ui/step.blood", "if st is .Some(ui.Input.Files { phase: .Dropped, .. }) { w.eph.files_over = .None }", "", [U]),
 ("record with bytes left over accepted", "pkg/ui/system.blood", "if r.bad || r.at != data.len { return .None }", "if r.bad { return .None }", [U]),
 ("text beyond the record read as empty", "pkg/ui/system.blood", "if r.bad || n > data.len - r.at { r.bad = true; return \"\" }", "if r.bad || n > data.len - r.at { return \"\" }", [U]),
 ("a slot sent twice", "pkg/ui/system.blood", "        if again { continue }\n", "        let _ = again\n", [H]),
 ("carry: drop after the drag's end", "pkg/ui/app/system.blood", "        r.system.next_ev = .Some((seq, ev))\n        return .Some((seq, carry_event(ui.engine.DROP_FILES, ev.a, ev.b, ev.t_ns)))", "        r.system.next_ev = .Some((seq, carry_event(ui.engine.DROP_FILES, ev.a, ev.b, ev.t_ns)))\n        return .Some((seq, ev))", [A]),
 ("carry: giving up is not told", "pkg/ui/app/system.blood", "            r.system.next_ev = .Some((r.live[wi].seq, carry_event(ui.engine.DROP_LEAVE, 0i32, 0i32, r.last_now_ns)))\n", "", [A]),
 ("carry: item leaves as a file", "pkg/ui/step.blood", "if w.eph.files_left_item { .ItemLeave }", "if false { .ItemLeave }", [U]),
 ("native view: Blood's caret stays", "pkg/ui/app/system.blood", "                r.live[i].session.scene.eph.caret = .None\n", "", [A]),
 ("native view: a drag in a field goes on selecting", "pkg/ui/app/system.blood", "                let _ = r.live[i].session.scene.eph.focus_to(ui.Id.none())\n", "", [A]),
 ("native view: the slot's own control loses focus", "pkg/ui/app/system.blood", "let stands = r.system.focus == .Some((host, slot)) && ", "let stands = false && ", [A]),
 ("native view: a secret field keeps the keyboard's secure state", "pkg/ui/app/system.blood", " && r.live[i].sh.core.ime_cursor.active == 0u32\n", "\n", [A]),
 ("quit without a window ignored", "pkg/ui/app/system.blood", ".Quit => { let _ = handle_quit_request(mut r, .App) }", ".Quit => ()", [A]),
 ("C: any text as a frame name", "pkg/ui/ui_system.h", "            if (!ok) return false;\n", "            (void)ok;\n", [H]),
 ("C: UTF-8 not checked", "pkg/ui/ui_system.h", "if (!sys_utf8_ok(out.ptr, len)) { r->bad = true; return (UiSysStr){ 0 }; }", "", [H]),
 ("C: a path accepted as a file name", "pkg/ui/ui_system.h", "!memchr(name.ptr, '/', name.len) &&", "", [H]),
 ("C: a window reads another's drop", "pkg/ui/ui_system.h", "(at->host != host || at->token != key >> 32)", "(at->token != key >> 32)", [H]),
 ("C: queue without a limit", "pkg/ui/ui_system.h", "g_sys_events.count < UI_SYS_MAX_QUEUED;", "true;", [H]),
 ("C: nothing wiped", "pkg/ui/ui_system.h", "    memset(ptr, 0, len);\n", "    (void)len;\n", [H, R]),
 ("pictures: the reader's copy not wiped", "pkg/ui/system.blood", "        std.mem.volatile_zero(mut room)\n", "", [R]),
 ("pictures: the host's copy kept after reading", "pkg/ui/ui_system.h", "        memcpy(out, rec->data, (size_t)size);\n", "        memcpy(out, rec->data, (size_t)size);\n        (void)ui_system_put_picture(0u, rec->data, size);\n", [R]),
 ("pictures: kept when nothing drags them", "pkg/ui/ui_system.h", "if (token != 0u) ui_system_forget_pictures(0u, token);", "(void)token;", [A, R]),
 ("pictures: kept when no view took them", "pkg/ui/app/system.blood", "{ p.forget() }\n    r.live", "{ let _ = p }\n    r.live", [A]),
 ("pictures: kept after the app ends", "pkg/ui/app/system.blood", "    ui.forget_pictures()\n", "", [A]),
 ("pictures: kept after their window closed", "pkg/ui/ui_system.h", "    ui_system_forget_pictures(host, 0u);\n    sys_lock();", "    sys_lock();", [H]),
 ("pictures: forgetting one forgets all", "pkg/ui/system.blood", "ui.engine.SYS_PICTURE_FORGET | (p.token.to_u64() << 32u64)", "ui.engine.SYS_PICTURE_FORGET", [U]),
 ("pictures: offered as files", "pkg/ui/step.blood", "} else if picture {", "} else if false {", [U]),
 ("pictures: a damaged list read in part", "pkg/ui/system.blood", "let .Some(p) = r.picture(data) else { return [] }", "let .Some(p) = r.picture(data) else { return out }", [U]),
 ("pictures: the desktop not told of a second kind", "pkg/ui/app/system.blood", "if want != had {", "if (want != 0u8) != (had != 0u8) {", [A]),
 ("pictures: dragged out under the file message", "pkg/ui/app/system.blood", "sh.system.drag_key = ui.engine.SYS_DRAG_PICTURE", "sh.system.drag_key = ui.engine.SYS_DRAG_FILE", [A]),
 ("Mac: the view answers for imported pictures", "pkg/ui/mac/system_mac.inc", "@implementation UiMetalView (UiSystem)\n", "@implementation UiMetalView (UiSystem)\n- (id)validRequestorForSendType:(NSString *)s returnType:(NSString *)r { (void)s; (void)r; return self; }\n", [H]),
 ("date: a day the app refused stays on screen", "pkg/ui/app/system.blood", "                r.system.dates[j].day = day\n", "", [A]),
 ("date: a field taken away still speaks", "pkg/ui/app/system.blood", "        let _ = vec_swap_remove_opt(mut r.system.dates, k)\n", "        k += 1u64\n", [A]),
 ("date: every year with 100 has a 29 February", "pkg/ui/system.blood", " && d.year % 100u32 != 0u32", "", [U]),
 ("C: 30 February accepted", "pkg/ui/ui_system.h", "label.len <= 255u && ui_system_day_ok(year, month, day)", "label.len <= 255u", [H]),
 ("C: an event nobody reads ends every wait", "pkg/ui/ui_system.h", "bool any = g_sys_reader && g_sys_events.count > 0u;", "bool any = g_sys_events.count > 0u;", [H]),
 ("Mac: a zoom leaves the slots where they were", "pkg/ui/mac/shell_mac.m", "        sys_rescaled(s);\n", "", [H]),
 ("Mac: a dragged picture's bytes only promised", "pkg/ui/mac/system_mac.inc", "return (NSPasteboardWritingOptions)0;", "return NSPasteboardWritingPromised;", [H]),
 ("surfaces: overlay not told to the host", "pkg/ui/system.blood", " | (if p.overlay { 4u32 } else { 0u32 })", "", [H]),
 ("C: a slot in an overlay refused", "pkg/ui/ui_system.h", "out->flags > 15u", "(out->flags & ~11u) != 0u", [H]),
 ("Mac: the overlay flag not read", "pkg/ui/mac/system_mac.inc", "    box.over = (sf->flags & UI_SYS_SURFACE_OVERLAY) != 0u;\n", "", [H]),
 ("Mac: the overlay layer put on top of every slot", "pkg/ui/mac/system_mac.inc", "    if (sys_over_overlay(view)) return 2u;\n", "", [H]),
 ("Mac: the slots not stacked when they move", "pkg/ui/mac/system_mac.inc", "    sys_stack(s, s->window.contentView);\n    [CATransaction commit];", "    [CATransaction commit];", [H]),
 ("Mac: a sheet keeps the keys from its own native view", "pkg/ui/mac/shell_mac.m", " || sys_over_overlay(view)) return false;", ") return false;", [H]),
 ("Mac: an overlay layer for a view that lies above it", "pkg/ui/mac/shell_mac.m", "bool has_sib = shell_has_sibling(s, true);", "bool has_sib = shell_has_sibling(s, false);", [H]),
 ("countdown: a second that passes is a new picture", "pkg/ui/window/countdown.blood", "rect: std.simd.f32x4.from_array([s.x, s.y, 0.0, 0.0]), byte_off: 0u32, byte_len: 0u32, ", "", [K]),
 ("countdown: the arc hidden, but at its place", "pkg/ui/window/countdown.blood", "ink: std.simd.f16x4.from_array([none, none, none, none]), ..t }", "ink: std.simd.f16x4.from_array([none, none, none, none]), ..st }", [K]),
 ("countdown: left out at once", "pkg/ui/window/countdown.blood", "c.counts.out = c.counts.out || c.counts.beside >= SPINS_BESIDE", "c.counts.out = true", [K]),
 ("countdown: told while it moves", "pkg/ui/window/countdown.blood", "    c.counts.told = same\n", "    c.counts.told = c.counts.fit\n", [K]),
 ("countdown: a menu over it ignored", "pkg/ui/window/countdown.blood", "        if !stands_free(decl, shown, node, box, x, y, c.radius() - c.width * 0.5 - 1.0) || !stands_free(decl, shown, d.text.to_u64(), box, x, y, 0.0) { return false }\n", "", [K]),
 ("countdown: cut off by its box ignored", "pkg/ui/window/countdown.blood", "if !ui.engine.is_no_clip(k) && !(box.x", "if false && !(box.x", [K]),
 ("countdown: another clock's given to the host", "pkg/ui/window/countdown.blood", "if !c.by_clock || c.period", "if c.period", [K]),
 ("countdown: taken back without the window's transaction", "pkg/ui/window/core.blood", "c.hand_countdowns(decl, shown) || spins_back", "{ let _ = c.hand_countdowns(decl, shown); spins_back }", [K]),
 ("countdown: no frames asked for", "pkg/ui/window/countdown.blood", "{ c.fit && !c.out }", "{ false && c.fit }", [K]),
 ("countdown: frames asked for without end", "pkg/ui/window/countdown.blood", "{ c.fit && !c.out }", "{ c.fit }", [K]),
 ("countdown: stuck in a covered window", "pkg/ui/app/runner.blood", "if r.live[j].sh.core.counts.beside_still() &&", "if false && r.live[j].sh.core.counts.beside_still() &&", [T]),
 ("C: a countdown's times not checked", "pkg/ui/ui_system.h", " && out->last < out->period;", ";", [H]),
 ("C: the arc a second behind", "pkg/ui/ui_system.h", "level[n++] = (float)(period - k) / p;", "level[n++] = (float)(period - k + 1u) / p;", [H]),
 ("Mac: a countdown stands still after sleep", "pkg/ui/mac/system_mac.inc", "selector:@selector(clockMoved:) name:NSWorkspaceDidWakeNotification", "selector:@selector(displayOptionsChanged:) name:NSWorkspaceDidWakeNotification", [H]),
 ("Mac: a countdown stays where it was before a zoom", "pkg/ui/mac/shell_mac.m", "        sys_make_countdowns(s);\n        sys_make_caret(s);\n        sys_rescaled(s);", "        sys_make_caret(s);\n        sys_rescaled(s);", [H]),
 ("Mac: a screen reader's text makes a new picture", "pkg/ui/mac/ui_frame_sig.h", "        TextRun r = runs[i];\n        r.byte_off = 0u;", "        TextRun r = runs[i];", [H]),
 ("caret: an old word taken", "pkg/ui/window/caret.blood", " || rev != c.caret.rev ||", " ||", [CT, T]),
 ("caret: the host's word taken before it was told", "pkg/ui/window/caret.blood", "!c.caret.takes || c.caret.unsent || c.caret.out", "!c.caret.takes || c.caret.out", [CT]),
 ("caret: none when the next letter comes", "pkg/ui/window/caret.blood", "        c.caret.unsent = true\n        c.caret.out = false\n", "        c.caret.unsent = true\n", [CT]),
 ("caret: two of them", "pkg/ui/window/caret.blood", "if c.caret.out && got is .Some((q, _)) {", "if false && got is .Some((q, _)) {", [CT]),
 ("caret: over a menu", "pkg/ui/window/caret.blood", "    if !stands_free(decl, shown, n, place, 0.0, 0.0, 0.0) { return .None }\n", "", [CT]),
 ("caret: cut off by its box ignored", "pkg/ui/window/caret.blood", "if !ui.engine.is_no_clip(k) && !(place.x", "if false && !(place.x", [CT]),
 ("caret: a sheet's own caret refused", "pkg/ui/window/spins.blood", "if over { j > node && shown.style[j].overlay } else", "if false { j > node && shown.style[j].overlay } else", [CT]),
 ("caret: another window's word taken", "pkg/ui/app/system.blood", "if r.live[i].sh.host_handle() != host || !r.live", "if !r.live", [T]),
 ("caret: beside a selection", "pkg/ui/slab/field.blood", "        if anchor == head {\n            shown.field_paints", "        if true {\n            shown.field_paints", [CT]),
 ("caret: beside a selection of several rows", "pkg/ui/slab/field.blood", "    if anchor == head { shown.field_paints", "    if true { shown.field_paints", [CT]),
 ("C: a caret of no size", "pkg/ui/ui_system.h", "out->overlay <= 1u && out->rect[2] > 0.0f && out->rect[3] > 0.0f;", "out->overlay <= 1u;", [H]),
 ("Mac: an old caret comes back", "pkg/ui/mac/system_mac.inc", "                if (ui_sys_u32(&r) != rev) return;\n", "", [H]),
 ("alert: an old one's answer taken", "pkg/ui/app/system.blood", "if rev != r.system.alert_rev || r.system.alert_done ||", "if r.system.alert_done ||", [A]),
 ("alert: an old one's text taken", "pkg/ui/app/system.blood", "if rev == r.system.alert_rev && !r.system.alert_done { r.system.queue.push(.AlertText", "if !r.system.alert_done { r.system.queue.push(.AlertText", [A]),
 ("alert: answered twice", "pkg/ui/app/system.blood", "            r.system.alert_done = true\n            r.system.alert_answer.push", "            r.system.alert_answer.push", [A]),
 ("alert: comes back while still declared", "pkg/ui/app/system.blood", "    if same && r.system.alert_done { return }\n", "", [A]),
 ("alert: a button that may be pressed now is not told", "pkg/ui/app/system.blood", "if same && r.system.alert_enabled == r.sh.system.alert.enabled { return }", "if same { return }", [A]),
 ("alert: the same question later is not shown", "pkg/ui/app/system.blood", "        r.system.alert_done = true\n        r.system.alert.clear()\n", "        r.system.alert_done = true\n", [A]),
 ("alert: drawn over the desktop's own", "pkg/ui/alert.blood", "    if v.host_alerts { return }\n", "", [AL]),
 ("alert: Return destroys", "pkg/ui/alert.blood", "if (role is .Default) ||", "if (role is .Default) || (role is .Destructive) ||", [AL]),
 ("alert: Cancel at the right", "pkg/ui/alert.blood", "alert_buttons(mut v, a, t, red, true)", "alert_buttons(mut v, a, t, red, false)", [AL]),
 ("alert: a disabled button answers", "pkg/ui/alert.blood", "    if enabled { v.button_box(", "    if true { v.button_box(", [AL]),
 ("selection: its colour ignored", "pkg/ui/slab/field.blood", "st.selection_ink ?? ", "", [AL]),
 ("pop-up: the item at the point not said", "pkg/ui/app/system.blood", " | (if how.at_point { 4u8 } else { 0u8 })", "", [A]),
 ("C: an alert enables a button it has not", "pkg/ui/ui_system.h", "if (out->enabled >> out->buttons != 0u || r->at", "if (r->at", [H]),
 ("C: a cleared field is not told", "pkg/ui/ui_system.h", "    if (len == 0u) return sys_emit(head, 9u, NULL, 0u, false); // cleared\n", "", [H]),
 ("Mac: the answer of an alert taken down", "pkg/ui/mac/system_mac.inc", "                if (!then || then->alert != alert) return; // the app took it down\n", "                if (!then) return;\n", [H]),
 ("Mac: the window behind an alert takes clicks", "pkg/ui/mac/shell_mac.m", "} else if (dst->window.attachedSheet && t != NSEventTypeFlagsChanged) {", "} else if (false) {", [H]),
 ("Mac: a pop-up's item not laid at the point", "pkg/ui/mac/system_mac.inc", "popUpMenuPositioningItem:target.at_point", "popUpMenuPositioningItem:nil", [H]),
 ("slot: its opacity left out", "pkg/ui/window/surface.blood", "alpha: if std.f32.is_finite(alpha) { ui.clamp01(alpha) } else { 0.0 }", "alpha: 1.0", [U, W2]),
 ("slot: a fade alone is no change", "pkg/ui/window/surface.blood", "        && f32_close(a.alpha, b.alpha)\n", "", [W2]),
 ("slot: its scale left out", "pkg/ui/window/surface.blood", "std.f32.is_finite(k) && k > 0.0 { k } else", "false { k } else", [U]),
 ("slot: gone at once when its box fades", "pkg/ui/slab/slab.blood", "    !(k is ui.engine.Kind.Spacer)", "    !(k is ui.engine.Kind.Spacer | ui.engine.Kind.Surface { slot: _ })", [U, FG]),
 ("slot: the leaving one beside the live one", "pkg/ui/window/surface.blood", "        if !again { place_surface(slot, i, true, mut shown) }", "        let _ = again\n        place_surface(slot, i, true, mut shown)", [U]),
 ("slot: leaving, but said to be there", "pkg/ui/window/surface.blood", "place_surface(slot, i, true, mut shown)", "place_surface(slot, i, false, mut shown)", [U, FG]),
 ("slot: that it leaves is not sent", "pkg/ui/system.blood", " | (if p.leaving { 8u32 } else { 0u32 }))", ")", [H]),
 ("C: a slot more than opaque", "pkg/ui/ui_system.h", "!(out->alpha >= 0.0f && out->alpha <= 1.0f) || ", "", [H]),
 ("C: a slot of no scale", "pkg/ui/ui_system.h", "!(out->scale > 0.0f) ||", "", [H]),
 ("motion: the system's change not taken", "pkg/ui/app/system.blood", "                    move_as_asked(mut r.live[i], want)\n", "                    let _ = want\n", [A]),
 ("motion: a new window moves in full", "pkg/ui/app/runner.blood", "    move_as_asked(mut lw, lw.spec.motion)\n", "    lw.session.set_motion(lw.spec.motion)\n", [A]),
 ("motion: the app's change undoes the system's", "pkg/ui/app/runner.blood", "        move_as_asked(mut lw, spec.motion)\n", "        lw.session.set_motion(spec.motion)\n", [A]),
 ("motion: none at all made more", "pkg/ui/app/runner.blood", "lw.sh.core.still && want is .Full", "lw.sh.core.still", [A]),
 ("Mac: a leaving view takes clicks", "pkg/ui/mac/system_mac.inc", "return self.leaving ? nil : [super hitTest:point];", "return [super hitTest:point];", [H]),
 ("Mac: the date gone before its box", "pkg/ui/mac/system_mac.inc", "if (!box.ends || (box.leaving && !box.isHidden)) continue;", "if (!box.ends) continue;", [H]),
 ("Mac: full screen shows the old size first", "pkg/ui/mac/shell_mac.m", " || (s->changing_fullscreen && ev.kind == 2u)", "", [H]),
 ("C: anything is a picture", "pkg/ui/ui_system.h", "    if (ui_system_picture_kind(data, len) == 0u) return 0u;\n", "", [H]),
 ("C: pictures without a limit", "pkg/ui/ui_system.h", "while (g_sys_pictures.head && (", "while (false && g_sys_pictures.head && (", [H]),
 ("C: menus nested without end", "pkg/ui/ui_system.h", "&& ++depth > UI_SYS_MENU_DEPTH) return false;", "&& ++depth > 1000u) return false;", [H]),
]
missed = 0
for name, file, old, new, tests in CASES:
    if only and name not in only: continue
    p = root / file; text = p.read_text()
    if text.count(old) != 1: print(f"STALE   {name}: found {text.count(old)} times"); missed += 1; continue
    p.write_text(text.replace(old, new))
    try: r = subprocess.run(["blood", "test", *tests], cwd=root, capture_output=True, text=True)
    finally: p.write_text(text)
    out = r.stdout + r.stderr; line = [l for l in out.splitlines() if "listed=" in l][-1:] or ["no result"]
    caught = r.returncode != 0 and "failed=0" not in line[0] and "refused=0" in line[0]
    if not caught: missed += 1
    print(f"{'caught ' if caught else 'MISSED '} {name}: {line[0]}", flush=True)
print(f"{len(CASES) if not only else len(only)} broken copies, {missed} not caught"); sys.exit(missed != 0)
