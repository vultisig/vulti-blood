#!/usr/bin/env python3
"""Breaks a copy of pkg/ui in one place at a time and expects the tests to notice.
broken.py <worktree of vultisig/blood at vulti/ui-render, changed and put back>... [-- name...]
With several worktrees the cases are shared out among them and run at the same time."""
import os, subprocess, sys, pathlib, tempfile, threading, queue
args = sys.argv[1:]; cut = args.index("--") if "--" in args else len(args)
roots = [pathlib.Path(a) for a in args[:cut]]; only = args[cut + 1:]
F, P, R, W = "pkg/ui/inspect/frames_tests.blood", "pkg/ui/session/pacing_tests.blood", "pkg/ui/app/runner_internal_tests.blood", "pkg/ui/window_host_tests.blood"
E, O, B, S, H = "pkg/ui/motion/ease_tests.blood", "pkg/ui/opt_in_motion_tests.blood", "pkg/ui/backdrop_tests.blood", "pkg/ui/blur_region_tests.blood", "pkg/ui/system_host_tests.blood"
PAGES = "pkg/ui/pages_tests.blood"
CASES = [ # name, file, old, new, tests that must fail
 ("recorder: a pause counted as a late frame", "pkg/ui/inspect/frames.blood", "                .Rest => false\n", "                .Rest => true\n", F),
 ("recorder: a hand at rest counted", "pkg/ui/inspect/frames.blood", ".Input => gap <= ui.FRAME_INPUT_PAUSE", ".Input => true", F),
 ("recorder: lost frames not counted", "pkg/ui/inspect/frames.blood", "            out.lost += 1u64\n", "", F),
 ("recorder: waiting charged to the last phase", "pkg/ui/inspect/frames.blood", "    if l.on { switch_phase(mut l, .None) }", "    if l.on { () }", F),
 ("recorder: ring read from the wrong end", "pkg/ui/inspect/frames.blood", "l.kept[(l.total + i) % n]", "l.kept[i]", F),
 ("pacing: input presented between ticks", "pkg/ui/session/pacing.blood", "    link_on && !p.due && p.heard_ns", "    link_on && false && p.heard_ns", P),
 ("pacing: work kept for ever without a tick", "pkg/ui/session/pacing.blood", " && now_ns < p.heard_ns + ui.PACE_HOLD_NS\n", "\n", P),
 ("pacing: late frames sampled at the clock", "pkg/ui/session/pacing.blood", "    p.tick_ns + missed * p.refresh_ns\n", "    let _ = missed\n    now_ns\n", P),
 ("pacing: a wavering tick thrown away", "pkg/ui/session/pacing.blood", "clock_ns - target_ns < p.refresh_ns / 2u64 { clock_ns }", "clock_ns - target_ns < 0u64 { clock_ns }", P),
 ("pacing: the queue never drains", "pkg/ui/session/pacing.blood", "    if p.ahead == 0u64 { p.due = true }\n", "    p.due = true\n", P),
 ("pacing: a missed tick counts as one", "pkg/ui/session/pacing.blood", "{ taken = (step + p.refresh_ns / 2u64) / p.refresh_ns }", "{ taken = 1u64 }", P),
 ("pacing: frames counted through a pause", "pkg/ui/session/pacing.blood", "    if now_ns >= p.frame_ns + ui.PACE_HOLD_NS { p.ahead = 0u64 }\n", "", P),
 ("runner: held work presented", "pkg/ui/app/runner.blood", "        if slot_holds(r.live[ix], pace) && !", "        if false && slot_holds(r.live[ix], pace) && !", R),
 ("runner: held work spins the loop", "pkg/ui/app/runner.blood", "            if !slot_holds(r.live[i], pace) ||", "            if true ||", R),
 ("runner: ticks not noted", "pkg/ui/app/runner.blood", "                r.live[ix].pace.tick(ev.t_ns, now)\n", "", R),
 ("runner: a key waits for the tick", "pkg/ui/app/runner.blood", "        } else if !waits_for_tick(ev) { hurry = true }\n", "        } else if ev.kind == ui.engine.EV_RESIZE { hurry = true }\n", R),
 ("runner: a scroll does not wait", "pkg/ui/app/runner.blood", "ev.kind == ui.engine.EV_MOVE || ev.kind == ui.engine.EV_SCROLL ||", "ev.kind == ui.engine.EV_MOVE ||", R),
 ("runner: a key hurries its own window only", "pkg/ui/app/runner.blood", "        r.live[i].pace.hurry()\n", "        if i > 0u64 { r.live[i].pace.hurry() }\n", R),
 ("typing: a frame handed over with every key", "pkg/ui/app/runner.blood", "    if slot_holds(lw, pace) { return }\n", "", "pkg/ui/app/typing_tests.blood"),
 ("typing: a key's work waits with its frame", "pkg/ui/app/runner.blood", "        if slot_holds(r.live[ix], pace) && !slot_hurries(r.live[ix]) {\n", "        if slot_holds(r.live[ix], pace) {\n", "pkg/ui/app/typing_tests.blood"),
 ("runner: sleeps with a key's work undone", "pkg/ui/app/runner.blood", " || slot_hurries(r.live[i]) { return 0u64 }", " { return 0u64 }", R),
 ("C: the last bytes of a frame not compared", "pkg/ui/ui_frame_same.h", "    if (len) memcpy(&w, p, len);\n", "", "pkg/ui/frame_same_tests.blood"),
 ("C: the display's queue never drained", "pkg/ui/ui_queue_drain.h", "    if (++d->late < UI_DRAIN_LATE) return false;\n", "    return false;\n", "pkg/ui/frame_same_tests.blood"),
 ("C: ticks let pass in vain for ever", "pkg/ui/ui_queue_drain.h", "++d->failed >= 2u", "++d->failed >= 200u", "pkg/ui/frame_same_tests.blood"),
 ("C: ticks let pass before the last one took effect", "pkg/ui/ui_queue_drain.h", "    if (d->settling > 0u) { d->settling--; return false; }\n", "", "pkg/ui/frame_same_tests.blood"),
 ("runner: the old clock after a slow update", "pkg/ui/app/runner.blood", "            r.live[i].session.sync_clock(if on_link { r.live[i].pace.on_grid(now) } else { now })\n", "            let _ = on_link\n", R),
 ("canvas: a slow ring stands still in every second refresh", "pkg/ui/canvas.blood", "            let part = s1 * std.f32.max(at, FILL_LEAST)\n", "            let part = std.f32.floor(s1 * std.f32.max(at, FILL_LEAST) * 2048.0) / 2048.0\n", "pkg/ui/canvas_tests.blood"),
 ("canvas: a ring that begins is whole", "pkg/ui/canvas.blood", "std.f32.max(at, FILL_LEAST)", "at", "pkg/ui/canvas_tests.blood"),
 ("C: the display put to sleep between two motions", "pkg/ui/ui_frame_same.h", "    if (same) return now_s >= h->until_s;", "    if (same) return true;", "pkg/ui/frame_same_tests.blood"),
 ("C: a frame a refresh while text is typed", "pkg/ui/ui_frame_same.h", "h->run >= UI_HOLD_RUN", "h->run >= 1u", "pkg/ui/frame_same_tests.blood"),
 ("C: the display asleep when frames begin", "pkg/ui/ui_frame_same.h", "now_s - h->last_s > 0.1)) h->until_s", "false)) h->until_s", "pkg/ui/frame_same_tests.blood"),
 ("recorder: a frame with nothing new counted late", "pkg/ui/inspect/frames.blood", "            out.unchanged += 1u64\n            through = .Some(.Rest)\n", "            out.unchanged += 1u64\n", F),
 ("recorder: a frame without a time judged", "pkg/ui/inspect/frames.blood", "s.shown_ns == 0u64 { through = .Some(.Rest); continue }", "s.shown_ns == 0u64 { continue }", F),
 ("spinner: handed over while it slides", "pkg/ui/window/spins.blood", "    c.spins_told = fit && same_spins(c.spins, c.spins_before)\n", "    c.spins_told = fit\n", "pkg/ui/spins_tests.blood"),
 ("spinner: shown twice", "pkg/ui/window/spins.blood", "        if c.spins_out { hide_spins(mut c) }\n", "", "pkg/ui/spins_tests.blood"),
 ("spinner: gone from Blood's frame before the host shows it", "pkg/ui/window/spins.blood", "c.spins_out || c.spins_beside >= SPINS_BESIDE", "true", "pkg/ui/spins_tests.blood"),
 ("spinner: handed over in a transaction that overtakes", "pkg/ui/window/spins.blood", "    c.spins_unsent = c.spins_unsent || had || c.spins_told\n    had\n", "    c.spins_unsent = c.spins_unsent || had || c.spins_told\n    had || c.spins_told\n", "pkg/ui/spins_tests.blood"),
 ("runner: a frame that nobody takes followed for ever", "pkg/ui/app/runner.blood", "        lw.followed = unsent\n", "", "pkg/ui/app/typing_tests.blood"),
 ("runner: the frame before a transaction stays on the display", "pkg/ui/app/runner.blood", "        if sync && !(unsent && lw.followed) { lw.session.scene.pending = lw.session.scene.pending.join(.Paint) }\n", "", "pkg/ui/app/typing_tests.blood"),
 ("runner: two arcs for ever in a covered window", "pkg/ui/app/runner.blood", "            r.live[j].sh.core.spins_beside = ui.engine.SPINS_BESIDE\n", "", "pkg/ui/app/typing_tests.blood"),
 ("pacing: a tick that is late taken for a covered window", "pkg/ui/session/pacing.blood", "link_on && p.heard_ns != 0u64 && now_ns >= p.heard_ns + ui.PACE_LINGER_NS", "link_on && p.heard_ns != 0u64 && now_ns >= p.heard_ns + ui.PACE_HOLD_NS", "pkg/ui/app/typing_tests.blood"),
 ("C: the host's arc ahead of Blood's by a refresh", "pkg/ui/ui_queue_drain.h", "2u : d->best - 1u", "2u : d->best", "pkg/ui/frame_same_tests.blood"),
 ("C: another secret, and nothing else, not shown", "pkg/ui/mac/ui_frame_sig.h", "    if (has_secret && !told_same) *shown_sig = 0u;\n", "    (void)shown_sig; (void)has_secret; (void)told_same;\n", "pkg/ui/frame_same_tests.blood"),
 ("C: the secret worked into the number that is kept", "pkg/ui/mac/ui_frame_sig.h", "if (!text_bytes || (r.align & 3u) == UI_RUN_SECRET || runs[i].byte_off", "if (!text_bytes || runs[i].byte_off", "pkg/ui/frame_same_tests.blood"),
 ("C: a text that only a reader gets makes a new picture", "pkg/ui/mac/ui_frame_sig.h", "        TextRun r = runs[i];\n        r.byte_off = 0u;\n", "        TextRun r = runs[i];\n", "pkg/ui/frame_same_tests.blood"),
 ("C: another mark in the same place not seen", "pkg/ui/mac/ui_frame_sig.h", "        h = ui_sig_mix(h, text_bytes + icons[i].byte_off, (size_t)ui_sig_least(r.byte_len, text_len - icons[i].byte_off));\n", "", "pkg/ui/frame_same_tests.blood"),
 ("secret: another one taken for the last", "pkg/ui/window/shell.blood", "same = rev != 0u64 && sh.secrets_sent[i] == (sh.secret_runs[i], rev)", "same = sh.secrets_sent[i].0 == sh.secret_runs[i]", W),
 ("secret: hidden and shown again taken for the last", "pkg/ui/window/shell.blood", "!sh.secret_runs.is_empty() && sh.secret_runs.len() == sh.secrets_sent.len()", "true", W),
 ("secret: a picture for the app counted as shown", "pkg/ui/window/shell.blood", "if onscreen && secrets_same(mut sh)", "if secrets_same(mut sh)", W),
 ("C: a frame a second with nothing new handed over", "pkg/ui/ui_frame_same.h", "if (!same && (h->last_s == 0.0 ||", "if ((h->last_s == 0.0 ||", "pkg/ui/frame_same_tests.blood"),
 ("ring: the seconds in its hole keep it with Blood", "pkg/ui/window/spins.blood", "    hole > 0.0 && dx", "    false && dx", "pkg/ui/spins_tests.blood"),
 ("ring: what reaches it lies under it", "pkg/ui/window/spins.blood", "dx * dx + dy * dy <= hole * hole", "dx * dx + dy * dy <= hole * hole * 2.0", "pkg/ui/spins_tests.blood"),
 ("ring: its track taken for it", "pkg/ui/window/spins.blood", "same_stroke(shown.live[live.from.to_u64() + j], now) { return false }", "same_stroke(shown.live[live.from.to_u64() + j], now) { () }", "pkg/ui/spins_tests.blood"),
 ("ring: filled to the end though half was asked", "pkg/ui/window/spins.blood", "if moves == SPIN_FILLS { set[1u64].to_f32() } else { 1.0 }", "1.0", "pkg/ui/spins_tests.blood"),
 ("C: a ring that turns as well accepted", "pkg/ui/ui_system.h", "ok && speed == 0.0f && out->period_ns", "ok && out->period_ns", H),
 ("C: a window without a length accepted", "pkg/ui/ui_system.h", "runs ? out->part > 0.0f &&", "runs ?", H),
 ("wire: its dots all at one place", "pkg/ui/canvas.blood", "cycle(t_ns, period_ns) + s0 / (1.0 + w)", "cycle(t_ns, period_ns)", "pkg/ui/canvas_tests.blood"),
 ("wire: the host not told how far each dot has come", "pkg/ui/window/spins.blood", "                spin.gone = set[0u64].to_f32()\n                spin.part = set[1u64].to_f32() - spin.gone\n", "                spin.part = set[1u64].to_f32() - set[0u64].to_f32()\n", "pkg/ui/spins_tests.blood"),
 ("wire: a curve taken for a line", "pkg/ui/window/spins.blood", "c[2u64], c[3u64], e[0u64], e[1u64]], half_w", "c[0u64], c[1u64], e[0u64], e[1u64]], half_w", "pkg/ui/spins_tests.blood"),
 ("spinner: over a menu", "pkg/ui/window/spins.blood", "(if over { j > node && shown.style[j].overlay } else { j > node || shown.style[j].overlay }) && overlaps", "false && overlaps", "pkg/ui/spins_tests.blood"),
 ("spinner: whole though it is cut off", "pkg/ui/window/spins.blood", "    let k = live.clip\n", "    let k = ui.Rect.zero()\n", "pkg/ui/spins_tests.blood"),
 ("spinner: taken back without a transaction", "pkg/ui/window/core.blood", "|| spins_back\n", "|| (spins_back && false)\n", "pkg/ui/spins_tests.blood"),
 ("spinner: frames go on though the host turns it", "pkg/ui/app/runner.blood", "    lw.session.scene.eph.spins_out = lw.sh.core.spins_out\n", "", "pkg/ui/app/typing_tests.blood"),
 ("C: a spinner that never turns accepted", "pkg/ui/ui_system.h", "speed >= 0.1f && speed <= 100.0f", "true", H),
 ("spinner: over a picture", "pkg/ui/window/spins.blood", "    for a in decl.images { if a.node == n { return true } }\n", "", "pkg/ui/spins_tests.blood"),
 ("spinner: over a painted mark", "pkg/ui/window/spins.blood", "    for a in decl.paints { if a.node == n { return true } }\n", "", "pkg/ui/spins_tests.blood"),
 ("spinner: over a rich editor's picture", "pkg/ui/window/spins.blood", "    for a in decl.rich_marks { if a.node == n { return true } }\n", "", "pkg/ui/spins_tests.blood"),
 ("spinner: over triangles", "pkg/ui/window/spins.blood", "    for a in decl.tris { if a.node.to_u64() >= node { return false } }\n", "", "pkg/ui/spins_tests.blood"),
 ("spinner: over a gradient or glass", "pkg/ui/window/spins.blood", " || style_shows(shown.style[i]) {", " {", "pkg/ui/spins_tests.blood"),
 ("spinner: the old size after a zoom", "pkg/ui/mac/shell_mac.m", "        sys_make_spins(s);\n        sys_make_countdowns(s);\n        sys_make_caret(s);\n        sys_rescaled(s);\n", "        sys_make_countdowns(s);\n        sys_make_caret(s);\n        sys_rescaled(s);\n", "pkg/ui/spins_tests.blood"),
 ("spinner: soft on another display", "pkg/ui/mac/shell_mac.m", "        sys_make_spins(s);\n        sys_make_countdowns(s);\n        sys_make_caret(s);\n        s->sync_next_present = true;\n", "        sys_make_countdowns(s);\n        sys_make_caret(s);\n        s->sync_next_present = true;\n", "pkg/ui/spins_tests.blood"),
 ("runner: each_frame sent at every turn", "pkg/ui/app/runner.blood", "    if !ticked && r.each_ns != 0u64", "    if false && r.each_ns != 0u64", R),
 ("runner: two windows still wake at rest", "pkg/ui/app/runner.blood", "r.live.len() > 1u64 && !r.shared_wake && cap", "r.live.len() > 1u64 && cap", R),
 ("window: stopping the link draws a frame", "pkg/ui/window/shell.blood", "    if link_only { extra_flags = extra_flags | ui.PRESENT_LINK_ONLY }\n", "    let _ = link_only\n", W),
 ("window: text left between pixels", "pkg/ui/window/shell.blood", "eff_kind is ui.engine.FrameKind.Idle && !unsettled", "eff_kind is ui.engine.FrameKind.Idle", W),
 ("window: a list not placed in a live resize", "pkg/ui/window/shell.blood", "        && !w.measure_host_changed(sh.host_text())", "        && !w.slab.v.reads_viewport && !w.measure_host_changed(sh.host_text())", W),
 ("window: a list not drawn anew after it", "pkg/ui/window/shell.blood", "    if resized && w.slab.v.reads_viewport {", "    if false && resized {", W),
 ("ease: slow end where the start should be", "pkg/ui/motion/motion.blood", "        .Out => (0.0f32, 0.58f32)", "        .Out => (0.42f32, 1.0f32)", E),
 ("ease: jumps when turned round", "pkg/ui/motion/spring.blood", "finite_pose(safe_target + x * (1.0 - y),", "finite_pose(safe_target + x * (1.0 - y) * 0.9,", E),
 ("enter_scale: starts at full size", "pkg/ui/slab/motion.blood", "x: style.scale * es, v: 0.0", "x: style.scale, v: 0.0", O),
 ("backdrops: see-through though less is asked", "pkg/ui/backdrop.blood", "    if b.look.reduce_transparency { return 1.0 }\n", "", B),
 ("backdrops: contrast ignored under glass", "pkg/ui/backdrop.blood", "    if !b.glass || !b.blurs || edge { return seen }", "    if !b.glass || !b.blurs { return seen }", B),
 ("blur: region too small for the last pass", "pkg/ui/ui_clips.h", "UI_BLUR_STEPS[p] * UI_BLUR_TAPS + 1.0f", "UI_BLUR_STEPS[p] * 2.0f + 1.0f", S),
 ("C: the report's path comes from anywhere", "pkg/ui/ui_system.h", "    return path && path[0] ? path : NULL;", "    return path && path[0] ? path : \"/tmp/ui-frames\";", H),
 ("C: a frame's numbers read backwards", "pkg/ui/ui_system.h", "(uint64_t)data[at + i] << (8u * (i % 8u))", "(uint64_t)data[at + i] << (8u * (7u - i % 8u))", H),
 ("report: a lost frame read as shown", "pkg/ui/examples/frames.blood", "shown_ns: n[5u64]", "shown_ns: n[4u64]", "pkg/ui/examples/frames_tests.blood"),
 ("pages: a page turned round starts over", "pkg/ui/slab/turns.blood", "        let (x, y, s, a) = match leave_of(prev, id) {", "        let (x, y, s, a) = match leave_of(prev, ui.Id.none()) {", PAGES),
 ("pages: a message midway stops a page", "pkg/ui/slab/motion.blood", "        if is_turn(decl.turns, i) { continue }\n", "", PAGES),
 ("pages: back goes the way in went", "pkg/ui/slab/turns.blood", "    if deeper == entering { 1.0 } else { -1.0 }", "    if entering { 1.0 } else { -1.0 }", PAGES),
 ("pages: a locked window keeps the words", "pkg/ui/slab/turns.blood", "        let end = if bare { r + 1u64 } else", "        let end = if false { r + 1u64 } else", PAGES),
 ("pages: a page still leaving stays over the lock", "pkg/ui/slab/turns.blood", "        if !o.private { continue }\n", "        if true { continue }\n", PAGES),
 ("pages: nothing leaves when the app forgets", "pkg/ui/step.blood", "                if !(pref is .Instant) { w.motion.turn_pref = .Some(pref) }\n", "", PAGES),
 ("pages: a shared tile is seen twice", "pkg/ui/slab/turns.blood", "s.tag) { shared = true;", "s.tag) {", PAGES),
 ("pages: a shared tile fades in with its page", "pkg/ui/slab/turns.blood", "    if !t.has_track(decl.id[i], .Shared) { return alpha }", "    if true { return alpha }", PAGES),
 ("pages: pictures stay behind", "pkg/ui/slab/turns.blood", "    if !image.is_none() { shown.fade_images.push(ImageAt { node: dst, image }) }\n", "", PAGES),
 ("pages: words stay behind", "pkg/ui/routing/projection.blood", "        if fades || i < kept_to {", "        if fades {", PAGES),
 ("sheet: goes on up", "pkg/ui/slab/turns.blood", "    if !t.sided { return if t.through && !entering { -1.0 } else { 1.0 } }", "    if !t.sided { return if !entering { -1.0 } else { 1.0 } }", PAGES),
 ("sheet: a click on it closes it", "pkg/ui/pages.blood", "ui.Style { overlay: true, blocks_input: true, ..v.decl", "ui.Style { ..v.decl", PAGES),
 ("swap: the old digit falls back", "pkg/ui/slab/turns.blood", "t.through && !entering { -1.0 }", "t.through && !entering { 1.0 }", PAGES),
 ("press: at once", "pkg/ui/routing/projection.blood", "        motion.transition(id, .Press, pose, to, t_ns,", "        motion.transition(id, .Press, ui.motion.Pose { x: to, v: 0.0 }, to, t_ns,", PAGES),
 ("lock: bare only where the place is still there", "pkg/ui/slab/turns.blood", "        if !still { return true }", "        if !still && t.now.find(decl.id, o.place) is .Some(_) { return true }", "pkg/ui/lock_tests.blood"),
 ("lock: the same key is enough", "pkg/ui/slab/turns.blood", "if n.private && decl.id", "if decl.id", "pkg/ui/lock_tests.blood"),
 ("lock: bare only for a message", "pkg/ui/slab/motion.blood", "let bare = prev.turns.len() > 0u64 && ", "let bare = turned && ", "pkg/ui/lock_tests.blood"),
 ("lock: what was leaving before stays", "pkg/ui/slab/motion.blood", "        if bare { break }\n", "", "pkg/ui/lock_tests.blood"),
 ("lock: letters in the dots' place", "pkg/ui/view.blood", "            let dots = secret_filler(len)\n", "            let dots = \"hunter-7431\"[i..i + 1u64]\n", "pkg/ui/lock_tests.blood"),
 ("signature: a shown secret counted in", "pkg/ui/gpu/encode.blood", "if live && shows_secret(decl, i) { RUN_SECRET } else ", "", "pkg/ui/secret_tests.blood"),
 ("swipe: thrown or not, only half counts", "pkg/ui/swipe.blood", "s.x + s.v * SWIPE_THROW > s.width * 0.5", "s.x > s.width * 0.5", PAGES),
 ("swipe: always leaves", "pkg/ui/swipe.blood", "    let leaves = may_leave && s.x", "    let leaves = true || s.x", PAGES),
 ("swipe: up and down counts too", "pkg/ui/swipe.blood", "sx.abs() < 1.5 * sy.abs() || ", "", PAGES),
 ("swipe: to the left as well", "pkg/ui/swipe.blood", "        if by <= 0.0 { return .None }\n", "", PAGES),
 ("swipe: through a sheet", "pkg/ui/swipe.blood", "if covered || !(width > 1.0)", "if !(width > 1.0)", PAGES),
 ("swipe: a page on its way back jumps", "pkg/ui/swipe.blood", "let at = ui.nonneg_f32(w.motion.at(s.page, .X, w.now_ns).x)", "let at: f32 = 0.0", PAGES),
 ("swipe: the page beneath stays for good", "pkg/ui/swipe.blood", "    w.swipe = .None\n    w.motion.swiped", "    w.motion.swiped", PAGES),
 ("swipe: both pages see-through though solid", "pkg/ui/swipe.blood", "    if !s.solid {\n        hold(", "    if true {\n        hold(", PAGES),
 ("swipe: the page goes back a quarter as it leaves", "pkg/ui/slab/turns.blood", "x: if id == t.swiped { laid.w } else ", "x: if false { laid.w } else ", PAGES),
 ("swipe: the next page starts from its side again", "pkg/ui/slab/turns.blood", "            .None => if t.was.find(prev.id, id) is .Some(j) {", "            .None => if t.was.find(prev.id, id) is .Some(j) && false {", PAGES),
 ("reader: told of the page beneath", "pkg/ui/routing/projection.blood", "{ op = 0.0 } }\n    shown.rest_at", "{ op = op } }\n    shown.rest_at", PAGES),
 ("reader: told where things are, not where they end", "pkg/ui/routing/projection.blood", "        if tracked { push_rest(", "        if false { push_rest(", "pkg/ui/a11y_motion_tests.blood"),
 ("reader: the frame drawn where things end", "pkg/ui/step.blood", "w.eph, layout)\n            w.slab.shown.swap_rest()\n", "w.eph, layout)\n", PAGES),
 ("reader: a shade that is a button", "pkg/ui/pages.blood", "        v.decorative()\n", "", "pkg/ui/a11y_motion_tests.blood"),
 ("focus: lost with a page from far", "pkg/ui/routing/projection.blood", "    if !(at.w > 0.0 && at.h > 0.0) { return .Some(i) }\n", "    if !(at.w > 0.0 && at.h > 0.0) { return .None }\n", "pkg/ui/a11y_motion_tests.blood"),
 ("reader: an animation of the app's own is not heard of", "pkg/ui/slab/motion.blood", "    if i < t.items.len() { t.items[i].s.seg.target } else { rest }", "    let _ = i\n    rest", "pkg/ui/s_tier_motion_a11y_tests.blood"),
 ("reader: told of every move of the fingers", "pkg/ui/swipe.blood", "    t.held = s.page\n", "", PAGES),
 ("reader: a text's padding as large as it is now", "pkg/ui/a11y.blood", "ui.nonneg_f32(pad.left * kx)", "ui.nonneg_f32(shown.style[i].pad.left)", PAGES),
 ("swipe: a solid page turns see-through as it leaves", "pkg/ui/slab/turns.blood", "solid: id == t.swiped && (", "solid: false && (", PAGES),
 ("swipe: a page that is out stays in the frame", "pkg/ui/slab/turns.blood", "if l.solid { !t.under_way(l.id, .X, t_ns) }", "if l.solid { !t.has_track(l.id, .X) }", PAGES),
 ("pages: a tile cut off on its way", "pkg/ui/routing/projection.blood", "{ p_clip = lifted_clip(decl, motion, shown, i, p_clip) }", "{ }", PAGES),
 ("pages: a tile led out over the edge", "pkg/ui/slab/motion.blood", "if in_turn(decl, i) && i < shown.rest_at.len()", "if false && i < shown.rest_at.len()", PAGES),
 ("C: a second report replaces the first", "pkg/ui/ui_system.h", "begun ? \"ab\" : \"wb\"", "\"wb\"", H),
 ("text: a quiet ink weighed by its own gray", "pkg/ui/mac/glyph_weight.h", "if (hi - lo <= UI_GLYPH_GRAY_SPREAD) {", "if (false && hi - lo <= UI_GLYPH_GRAY_SPREAD) {", "pkg/ui/mac_text_tests.blood"),
 ("text: white strokes as thin as black ones", "pkg/ui/mac/glyph_weight.h", "return on_light ? 0u : UI_GLYPH_WEIGHTS - 1u;", "(void)on_light; return 0u;", "pkg/ui/mac_text_tests.blood"),
 ("text: the pitch of a run read from the tracking", "pkg/ui/ui_clips.h", "(lane1 >> 19u) & 0xFFFu", "(lane1 >> 8u) & 0xFFFu", "pkg/ui/mac_text_tests.blood"),
 ("text: close lines get no more room", "pkg/ui/ui_clips.h", "return fmaxf(h, fminf(lines * line_h + 0.5f, 1e7f));", "(void)lines; return h;", "pkg/ui/mac_text_tests.blood"),
 ("text: later lines at the face's own height", "pkg/ui/mac/metal_mac.m", "if (pitch > 0.0f) by = tr->rect[1] + frame_h - first_y + (float)(first + li) * pitch;", "", "pkg/ui/mac_text_tests.blood"),
 ("ahead: another letter found", "pkg/ui/mac/glyph_ahead.h", "if (g->glyph == glyph && g->bin == (bin & 3u)) return g;", "if (g->bin == (bin & 3u)) return g;", "pkg/ui/mac_text_tests.blood"),
 ("ahead: every weight of a fade is made", "pkg/ui/mac/glyph_ahead.h", "pass < 2u && p->sets < UI_AHEAD_SETS;", "pass < 2u;", "pkg/ui/mac_text_tests.blood"),
 ("ahead: the next page's red is not thought of", "pkg/ui/mac/glyph_ahead.h", "(uint32_t)(pass == 0u ? p->seen[i] : p->weights)", "(uint32_t)p->seen[i]", "pkg/ui/mac_text_tests.blood"),
 ("signs: blended in linear light", "pkg/ui/mac/shaders.metal.inc", "return tint * (txb_sign_coverage(tex.a, tint) * clip_cov);", "return tint * (tex.a * clip_cov);", "pkg/ui/mac_text_tests.blood"),
 ("signs: always taken to be on a dark ground", "pkg/ui/mac/shaders.metal.inc", "0.7152f, 0.0722f))), 0u);", "0.7152f, 0.0722f))), 2u);", "pkg/ui/mac_text_tests.blood"),
]
todo = queue.Queue(); picked = [c for c in CASES if not only or c[0] in only]
for c in picked: todo.put(c)
missed = []; done = []; lock = threading.Lock()
def work(root):
    # Blood keeps a cache for every folder it has seen and never prunes it: keep it here, then drop it.
    with tempfile.TemporaryDirectory(prefix="ui-render-broken-") as cache:
        drain(root, dict(os.environ, BLOOD_CACHE_DIR=cache))
def drain(root, env):
    while True:
        try: name, file, old, new, tests = todo.get_nowait()
        except queue.Empty: return
        p = root / file; text = p.read_text() if p.exists() else ""
        if text.count(old) != 1:
            with lock: missed.append(name); print(f"STALE   {name}: found {text.count(old)} times", flush=True)
            continue
        p.write_text(text.replace(old, new))
        try: r = subprocess.run(["blood", "test", tests], cwd=root, env=env, capture_output=True, text=True)
        finally: p.write_text(text)
        out = r.stdout + r.stderr; line = ([l for l in out.splitlines() if "listed=" in l] or ["no result"])[-1]
        caught = r.returncode != 0 and "failed=0" not in line and "refused=0" in line
        with lock:
            done.append(name)
            if not caught: missed.append(name)
            print(f"{'caught ' if caught else 'MISSED '} {name}: {line}", flush=True)
threads = [threading.Thread(target=work, args=(r,)) for r in roots]
[t.start() for t in threads]; [t.join() for t in threads]
print(f"{len(done)} of {len(picked)} broken copies run, {len(missed)} not caught or not found"); sys.exit(bool(missed) or len(done) != len(picked))
