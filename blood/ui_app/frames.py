#!/usr/bin/env python3
"""Our pages beside the Swift app's, by the frames of what a screen reader is told of.

  VULTI_FRAMES=<folder> blood test app -k "pages of the Mac's reference"     writes ours
  frames.py <that folder> [state...]                                         compares them

The Mac's are reports/handoff/mac/ui/reference/frames. For each state and window: the sheet's or the column's size, the texts that
one side alone has, and for those of both where they lie: from the sheet's or the box's left, and from the one above. A text's own
width is not compared: with no window it is an estimate here. Nothing is judged; the list is for a person.
"""
import csv, re, sys
from pathlib import Path

MAC = Path(__file__).resolve().parents[2] / "reports/handoff/mac/ui/reference/frames"
CHROME = {"software key", "Lock", "Inbox", "Settings", "Search", "Back", "Edit", "Add", "Sort", "Show", "more", "Add device", "Opened with your key"}

def read(p):
    out = []
    for r in csv.DictReader(open(p), delimiter="\t", quoting=csv.QUOTE_NONE):
        try: x = [float(r[k]) for k in "xywh"]
        except (TypeError, ValueError): continue
        t = re.sub(r" / (<NSAcc.*|\d)$", "", (r["text"] or "").strip()).replace(" / ", "")
        out.append((r["role"], t, *x))
    return out

def frame(all, sheet):
    """The sheet, or the column of boxes: x, y, w, h."""
    if sheet and all[0][0] == "AXSheet": return all[0][2:]
    groups = [r for r in all if r[0] == "AXGroup"]
    if sheet:
        buttons = [r for r in all if r[1] in ("Cancel", "Done") and r[0] == "AXButton"]
        if not buttons: return None
        b = buttons[-1]
        # Any role: a dialog has its own. Not the window, nor what scrolls in it.
        inside = [g for g in all if g[4] < 600 and g[3] > 0 and g[5] > 60 and g[0] != "AXScrollArea" and g[2] <= b[2] and g[3] <= b[3] and g[2] + g[4] >= b[2] + b[4] and g[3] + g[5] >= b[3] + b[5]]
        return max(inside, key=lambda g: g[4] * g[5])[2:] if inside else None
    wide = [g for g in groups if g[3] >= 52 and 200 < g[4] < 899 and g[5] > 10]
    return max(wide, key=lambda g: g[4])[2:] if wide else None

def n(v): return f"{v:.1f}".rstrip("0").rstrip(".")

def one(state, small, ours):
    name = state + ("-small" if small else "")
    if not (MAC / f"{name}.tsv").exists() or not (ours / f"{name}.tsv").exists(): return
    a, b = read(MAC / f"{name}.tsv"), read(ours / f"{name}.tsv")
    sheet = a[0][0] == "AXSheet"
    fa, fb = frame(a, sheet), frame(b, sheet)
    # A sheet of the Mac's that is a page here: by their boxes.
    if sheet and fa and not fb: fa, fb = frame(a, False), frame(b, False)
    print(f"\n## {name}: " + ("sheet" if sheet else "column"))
    if fa and fb: print(f"   Mac {n(fa[2])}" + (f" x {n(fa[3])}" if sheet else f" from {n(fa[0])}") + f", ours {n(fb[2])}" + (f" x {n(fb[3])}" if sheet else f" from {n(fb[0])}"))
    ta = [r for r in a if r[1] and r[1] not in CHROME and r[0] not in ("AXWindow", "AXValueIndicator", "AXScrollBar", "AXCheckBox")]
    tb = [r for r in b if r[1] and r[1] not in CHROME and r[0] not in ("AXCheckBox",)]
    ka, kb = [r[1] for r in ta], [r[1] for r in tb]
    print("   the Mac alone: " + ("; ".join(dict.fromkeys(k[:60] for k in ka if k not in kb)) or "-"))
    print("   ours alone: " + ("; ".join(dict.fromkeys(k[:60] for k in kb if k not in ka)) or "-"))
    if not (fa and fb): return
    last = None
    for k in dict.fromkeys(x for x in ka if x in kb):
        x, y = next(r for r in ta if r[1] == k), next(r for r in tb if r[1] == k)
        step = "" if last is None else f"  down {n(x[3] - last[0])} | {n(y[3] - last[1])}"
        print(f"   {k[:34]:34} {x[0]:14} left {n(x[2] - fa[0])} | {n(y[2] - fb[0])}{step}  high {n(x[5])} | {n(y[5])}")
        last = (x[3], y[3])

ours = Path(sys.argv[1])
states = sys.argv[2:] or sorted({p.stem.removesuffix("-small") for p in ours.glob("*.tsv")})
print("The Mac's | ours, in points")
for s in states:
    for small in (False, True): one(s, small, ours)
