#!/usr/bin/env python3
"""The extension with its rules for boxes and hosts in Blood.

  apply.py <extension, e.g. blood/ext/browser or what own.py made> <boxes.wasm> <folder to make>

background.js there: the released functions that say which box is which are cut out, boxes.js and boxes.wasm take their place. What types and presses stays the released
code, taken from the same background.js, not copied here."""
import json, shutil, sys
from pathlib import Path

here = Path(__file__).resolve().parent
of, wasm, to = map(Path, sys.argv[1:])
if to.exists(): shutil.rmtree(to)
shutil.copytree(of, to)
t = (of / "background.js").read_text()

def once(old, new):
    global t
    if t.count(old) != 1: sys.exit(f"apply: {t.count(old)} times in background.js: {old[:90]}")
    t = t.replace(old, new)
def between(a, b, whole=None):
    s = whole or t
    if s.count(a) < 1: sys.exit(f"apply: not in background.js: {a[:90]}")
    i = s.index(a); j = s.index(b, i)
    return s[i:j]

old = {f: between(f"function {f}(", "\n}\n") + "\n}\n" for f in ["fillInPage", "cardInPage", "fillChangeInPage", "stepProbe"]}
send = between("  if (submit && last) {\n", "  // What is reported filled is what holds", old["fillInPage"])
def cut(s, a, b):
    if s.count(a) != 1: sys.exit(f"apply: {a[:80]}")
    return s.replace(a, b)
send = cut(send, "const boxes = 'input[type=\"password\"], ' + textish;", "const boxes = 'input[type=\"password\"], input[type=\"text\"], input[type=\"email\"], input[type=\"tel\"], input[type=\"number\"], input:not([type])';\n    const label = (el) => `${el.name} ${el.id} ${el.placeholder} ${el.getAttribute(\"aria-label\") || \"\"}`;\n    // One that the page has added since counts as one the user has to fill in.\n    const looksLikeCode = (el) => !els.includes(el) || plan.codes.includes(els.indexOf(el));")
send = cut(send, between("    // Two password boxes, or one for a new password: a sign-up", "    // A password box the form has not shown", send), "")
send = cut(send, "if (!open && passwords.length <= 1 && !fresh) {", "// Two password boxes, or one for a new password: a sign-up, change or reset form, which the user checks.\n    if (!open && plan.single && !(pw && plan.fresh)) {")
card = between("  // As a person's typing is seen", "\n}\n", old["cardInPage"])

js = (here / "boxes.js").read_text()
for mark, part in [("@@SEND@@\n", send), ("@@CARD@@", card)]:
    if js.count(mark) != 1: sys.exit(f"apply: boxes.js {mark}")
    js = js.replace(mark, part)

for f in ["cardInPage", "fillChangeInPage", "stepProbe"]: once(old[f], "")
once(old["fillInPage"], js)
# Which hosts belong together.
once(between("const lastTwo = ", "// Whether two hosts are one site"), "")
once("  if (a && a !== b && mayShareSite(a, b)) await askSites([a, b]);\n  return oneSite(a, b);", "  if (!a || !b) return false;\n  if (a === b) return true;\n  if (!(await mayShareSite(a, b))) return false;\n  await askSites([a, b]);\n  return oneSite(a, b);")
once("  if (!a || !b) return false;\n  if (a === b) return true;\n  if (!mayShareSite(a, b)) return false;\n  if (!knownSites", "  if (!knownSites")
once(between("// Domains whose every host", "// The page a login was submitted on"), "")
once(between("const CARD_PROVIDERS = [", "// In a frame of the tab's own site: the hosts"), "")
once("  const why = (x) => (x.moved", "  const apart = async (all) => { for (const h of all || []) if (!(await fillsTogether(h, host))) return true; return false; };\n  const why = async (x) => (x.moved")
once("(x.frames || []).some((h) => !fillsTogether(h, host)) ?", "(await apart(x.frames)) ?")
if t.count("reason = why(x);") != 2: sys.exit("apply: why")
t = t.replace("reason = why(x);", "reason = await why(x);")
once("  if (one ? fillsTogether(hostOf(now.url), host)", "  if (one ? await fillsTogether(hostOf(now.url), host)")
once("  const inFrame = (func, args) => chrome.scripting.executeScript({ target: { tabId: tab.id, frameIds: [frameId] }, func, args }).then(", "  const inFrame = (type, args) => type({ tabId: tab.id, frameIds: [frameId] }, args).then(")
once("inFrame(fillInPage, args)", "inFrame(loginIn, args)")
once("chrome.scripting.executeScript({ target, func: fillChangeInPage, args: [host, f.current || \"\", f.new || \"\"] })", "changeIn(target, [host, f.current || \"\", f.new || \"\"])")
once("inFrame(fillChangeInPage, ", "inFrame(changeIn, ")
once("chrome.scripting.executeScript({ target: { tabId: tab.id, allFrames: true }, func: stepProbe })", "stepIn({ tabId: tab.id, allFrames: true })")
once("chrome.scripting.executeScript({ target: { tabId: tab.id, frameIds: [0] }, func: fillInPage, args })", "loginIn({ tabId: tab.id, frameIds: [0] }, args)")
once("chrome.scripting.executeScript({ target: { tabId: tab.id, allFrames: true }, func: fillInPage, args })", "loginIn({ tabId: tab.id, allFrames: true }, args)")
once("chrome.scripting.executeScript({ target: { tabId: tab.id, allFrames: true }, func: fillInPage, args: [h, ...args.slice(1)] })", "loginIn({ tabId: tab.id, allFrames: true }, [h, ...args.slice(1)])")
once("    const near = [...new Set(shown.filter((h) => typeof h === \"string\" && h !== host && fillsTogether(h, host)))];", "    const near = [];\n    for (const h of new Set(shown)) if (typeof h === \"string\" && h !== host && (await fillsTogether(h, host))) near.push(h);")
once("chrome.scripting.executeScript({\n    target: { tabId: tab.id, frameIds: [0] },\n    func: fillChangeInPage,\n    args: [host, current, next, username, was],\n  });", "changeIn({ tabId: tab.id, frameIds: [0] }, [host, current, next, username, was]);")
once("else if (fillsTogether(frame, top))", "else if (await fillsTogether(frame, top))")
once("  const own = [...new Set([host, ...all.filter((h) => typeof h === \"string\" && fillsTogether(h, host))])];", "  const own = [host];\n  for (const h of new Set(all)) if (typeof h === \"string\" && h !== host && (await fillsTogether(h, host))) own.push(h);")
once("    if (typeof h === \"string\" && cardProvider(h) && !own.includes(h)) providers[h] = cardProvider(h);", "    if (typeof h !== \"string\" || own.includes(h)) continue;\n    const name = await cardProvider(h);\n    if (name) providers[h] = name;")
once("inFrames(tab, cardInPage, [to.hosts, card, Object.keys(to.providers)])", "inFrames(tab, null, [to.hosts, card, Object.keys(to.providers)], cardIn)")
once("inFrames(tab, cardInPage, [to.hosts, null, Object.keys(to.providers)])", "inFrames(tab, null, [to.hosts, null, Object.keys(to.providers)], cardIn)")
once("async function inFrames(tab, func, args) {", "async function inFrames(tab, func, args, run = (target) => chrome.scripting.executeScript({ target, func, args })) {")
once("    runs = await chrome.scripting.executeScript({ target: { tabId: tab.id, allFrames: true }, func, args });\n  } catch {\n    // The top frame", "    runs = await run({ tabId: tab.id, allFrames: true }, args);\n  } catch {\n    // The top frame")
once("...(await chrome.scripting.executeScript({ target: { tabId: tab.id, frameIds: [f.frameId] }, func, args }).catch(() => []))", "...(await run({ tabId: tab.id, frameIds: [f.frameId] }, args).catch(() => []))")
# Loaded while the app is asked, not after: the popup's first question ends with one for the rules.
once('    if (msg.type === "state") {\n', '    if (msg.type === "state") {\n      blood().catch(() => {});\n')
for gone in ["cardInPage", "fillChangeInPage", "stepProbe", "lastTwo", "ONE_OWNER", "CARD_PROVIDERS"]:
    left = [l for l in t.splitlines() if gone in l and not l.lstrip().startswith("//")]
    if left: sys.exit(f"apply: {gone} is still asked for: {left[0]}")
(to / "background.js").write_text(t)
shutil.copy(wasm, to / "boxes.wasm")
m = json.loads((to / "manifest.json").read_text())
m["content_security_policy"] = {"extension_pages": "script-src 'self' 'wasm-unsafe-eval'; object-src 'self'"}
(to / "manifest.json").write_text(json.dumps(m, indent=2, ensure_ascii=False) + "\n")
