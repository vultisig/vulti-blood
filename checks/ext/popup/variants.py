#!/usr/bin/env python3
"""variants.py EXTENSION first.wasm canvas.wasm OUT      three copies of the extension for the trial: OUT/js as it is, OUT/wasm, whose popup asks
first.wasm what to show when it opens, and OUT/canvas, where the toolkit makes the first frame of the same page: made and not painted, so the least that way can take.
Both note when the popup is usable (`__ready`), and nothing else is changed."""
import json, shutil, sys
from pathlib import Path
ext, wasm, canvas, out = map(Path, sys.argv[1:5]); out.mkdir()
def once(t, a, b):
    if t.count(a) != 1: sys.exit(f"variants: popup.js is not as expected: {a[:50]}")
    return t.replace(a, b)
for kind in ("js", "wasm", "canvas"):
    to = out / kind; shutil.copytree(ext, to); t = (to / "popup.js").read_text()
    t = once(t, "  watchLock(state.locked);\n  // The keyboard", "  globalThis.__ready = performance.now();\n  watchLock(state.locked);\n  // The keyboard")
    t = once(t, '  const state = await send({ type: "state" });\n', '  const state = await send({ type: "state" });\n  globalThis.__told = performance.now();\n')
    if kind == "wasm":
        shutil.copy(wasm, to / "first.wasm")
        m = json.loads((to / "manifest.json").read_text()); m["content_security_policy"] = {"extension_pages": "script-src 'self' 'wasm-unsafe-eval'; object-src 'self'"}; (to / "manifest.json").write_text(json.dumps(m, indent=2, ensure_ascii=False))
        # Loaded beside the question to the app, so that the two waits lie over each other.
        a = t.index("  if (state?.api !== API) {"); b = t.index("  if (state.last) {\n    fromList = false;")
        t = t[:a] + """  const w = (await blood).instance.exports, room = w.blood_alloc(65536, 8);
  const n = new TextEncoder().encodeInto(JSON.stringify(state ?? {}), new Uint8Array(w.memory.buffer, room, 16384)).written;
  const k = Number(w.vp_first(room, n, room + 16384, 49152));
  const steps = JSON.parse(new TextDecoder().decode(new Uint8Array(w.memory.buffer, room + 16384, k)));
  const el = (id) => (id === "card-label" ? $("fill-card").querySelector(".label") : $(id));
  for (const [what, a, b, c] of steps) {
    if (what === "t") el(a).textContent = tr(b, c);
    else if (what === "show") el(a).hidden = false;
    else if (what === "hide") el(a).hidden = true;
    else if (what === "value") el(a).value = b;
    else if (what === "note") notice(tr(a));
    else if (what === "vaults") showVaults(state.vaults);
    else if (what === "reload") chrome.runtime.reload();
  }
  shownHost = state?.host;
  if (steps.some(([w, a]) => w === "hide" && a === "actions")) return;
""" + t[b:]
        t = 'const blood = WebAssembly.instantiateStreaming(fetch("first.wasm"));\n' + t
    if kind == "canvas":
        shutil.copy(canvas, to / "canvas.wasm")
        m = json.loads((to / "manifest.json").read_text()); m["content_security_policy"] = {"extension_pages": "script-src 'self' 'wasm-unsafe-eval'; object-src 'self'"}; (to / "manifest.json").write_text(json.dumps(m, indent=2, ensure_ascii=False))
        t = once(t, "  globalThis.__ready = performance.now();\n", """  const w = (await blood).instance.exports, room = w.blood_alloc(16384, 8);
  const p = w.vk_open(room, new TextEncoder().encodeInto(JSON.stringify(state), new Uint8Array(w.memory.buffer, room, 16384)).written);
  if (w.vk_step(p, 1000000n, 0, 0, 0) < 2000) throw new Error("no frame");
  globalThis.__ready = performance.now();
""")
        t = """const pen = new OffscreenCanvas(10, 10).getContext("2d"); pen.font = "100px system-ui";
const blood = WebAssembly.instantiateStreaming(fetch("canvas.wasm"), { env: { pg_advance: (face, c) => pen.measureText(String.fromCodePoint(c)).width / 100 } });
""" + t
    (to / "popup.js").write_text(t)
