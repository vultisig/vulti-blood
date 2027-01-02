#!/usr/bin/env python3
"""sizes.py: how large each package is, version by version, beside the released app (reports/production/sizes.tsv, and sizes.md made from it).

  sizes.py measure VERSION FILE...     the sizes of finished packages (.deb .rpm .AppImage .exe .msi .apk .aab .zip .xpi .tar.gz, a Mac's .app or .dmg) into the table; one already there is replaced
  sizes.py put VERSION PLATFORM WHAT BYTES [NOTE]      one that was measured by another, an iPhone's on a Mac
  sizes.py why VERSION PLATFORM WHAT REASON            why one has grown by more than 2 %
  sizes.py table                       writes sizes.md
  sizes.py check                       for the fast gate: sizes.md is the table's; no package of the newest version is over 2 % larger than in the version before that has it, unless
                                       `why` says why. It builds nothing: what was not measured is listed in sizes.md as not measured, and is not red

WHAT: package (what a person downloads), installed (the files it lays down), program (the largest program or library of ours in it). Bytes. `released` is a version too."""
import io, re, subprocess, sys, tarfile, tempfile, zipfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]; TSV, MD = root / "reports/production/sizes.tsv", root / "reports/production/sizes.md"
GROWN, WHATS = 2.0, ("package", "installed", "program")
ORDER = ["linux-x64 .deb", "linux-x64 .rpm", "linux-x64 .AppImage", "linux-arm64 .deb", "linux-arm64 .rpm", "linux-arm64 .AppImage", "windows-x64 .exe", "windows-x64 .msi", "windows-arm64 .exe", "windows-arm64 .msi",
         "mac .app", "mac .dmg", "iphone .app", "android-arm64 .apk", "android-arm64 .aab", "wear-arm64 .apk", "wear .aab", "apple-watch .app", "web .zip", "extension chrome .zip", "extension firefox .xpi",
         "vulti-agent linux-x64 .tar.gz", "vulti-agent linux-arm64 .tar.gz", "vulti-agent mac-arm64 .tar.gz", "vulti-agent mac-x64 .tar.gz", "vulti-agent windows-x64 .tar.gz"]


def read():
    rows = {}
    for n, l in enumerate(TSV.read_text().splitlines(), 1) if TSV.is_file() else []:
        if not l or l[0] == "#": continue
        v, p, w, b, note, why = (l.split("\t") + [""] * 6)[:6]
        if p not in ORDER or w not in WHATS or not b.isdigit() or (v, p, w) in rows: sys.exit(f"sizes: {TSV.name}:{n}: {l}")
        rows[v, p, w] = [int(b), note, why]
    return rows


def key(v): return (0, 0) if v == "released" else tuple(int(x) for x in v.split("."))


def write(rows):
    out = ["# version\tplatform\twhat\tbytes\tnote\twhy it grew (release/sizes.py)"]
    for (v, p, w), (b, note, why) in sorted(rows.items(), key=lambda r: (key(r[0][0]), ORDER.index(r[0][1]), WHATS.index(r[0][2]))): out.append("\t".join((v, p, w, str(b), note, why)).rstrip("\t"))
    TSV.write_text("\n".join(out) + "\n"); MD.write_text(table(rows))


def num(b): return f"{b:,}"


def table(rows):
    vs = sorted({r[0] for r in rows} - {"released"}, key=key); last = vs[-4:]
    s = ["# How large the packages are", "", "Written by `release/sizes.py` from `sizes.tsv`; not by hand. Bytes. \"Released\" is the released app, built from its source where the note says so. A package that grew by more than 2 % "
         "against the version before needs a reason (`sizes.py why`), or the fast gate is red.", "", f"| Package | | Released | {' | '.join(last)} |", "|---|---|--:|" + "--:|" * len(last)]
    for p in ORDER:
        for w in WHATS:
            if not any((v, p, w) in rows for v in ("released", *last)): continue
            cell = [num(rows[v, p, w][0]) if (v, p, w) in rows else "not measured" for v in ("released", *last)]
            s.append(f"| {p} | {w} | " + " | ".join(cell) + " |")
    none = [p for p in ORDER if not any((last[-1], p, w) in rows for w in WHATS)] if last else ORDER
    s += ["", f"**Not measured in {last[-1] if last else 'any version'}:** {', '.join(none) or 'none'}."]
    notes = [f"- {v}, {p}, {w}: {r[1]}" for (v, p, w), r in rows.items() if r[1] and v in ("released", *last)]; whys = [f"- {v}, {p}, {w}: {r[2]}" for (v, p, w), r in rows.items() if r[2]]
    if notes: s += ["", "**Notes**", "", *notes]
    if whys: s += ["", "**Why it grew**", "", *whys]
    return "\n".join(s) + "\n"


def files_of(f):
    """name -> size of what the package lays down"""
    n = f.name
    if f.is_dir(): return {str(x.relative_to(f)): x.stat().st_size for x in f.rglob("*") if x.is_file() and not x.is_symlink()}
    if n.endswith(".deb"):
        d = subprocess.run(["dpkg-deb", "--fsys-tarfile", str(f)], capture_output=True, check=True).stdout; return {m.name: m.size for m in tarfile.open(fileobj=io.BytesIO(d)) if m.isfile()}
    if n.endswith(".tar.gz"): return {m.name: m.size for m in tarfile.open(f) if m.isfile()}
    if n.endswith(".rpm"): return {l.split(" ", 1)[1]: int(l.split(" ", 1)[0]) for l in subprocess.run(["rpm", "-qp", "--qf", "[%{FILESIZES} %{FILENAMES}\n]", str(f)], capture_output=True, text=True, check=True).stdout.splitlines()}
    if n.endswith(".msi"):
        with tempfile.TemporaryDirectory() as t: subprocess.run(["msiextract", "-C", t, str(f)], capture_output=True, check=True); return files_of(Path(t))
    if n.endswith((".apk", ".aab", ".zip", ".xpi")): return {i.filename: i.file_size for i in zipfile.ZipFile(f).infolist() if not i.is_dir()}
    return {}


def platform(f):
    n = f.name.lower(); arm = re.search(r"arm64|aarch64", n)
    end = next((e for e in (".tar.gz", ".deb", ".rpm", ".appimage", ".exe", ".msi", ".apk", ".aab", ".zip", ".xpi", ".app", ".dmg") if n.endswith(e)), None)
    if not end: sys.exit(f"sizes: what is {f}?")
    if end == ".tar.gz": m = re.search(r"vulti-agent-(linux|macos|windows)-(x64|arm64)", n); return m and f"vulti-agent {m[1].replace('macos', 'mac')}-{m[2]} .tar.gz"
    if end in (".deb", ".rpm", ".appimage"): return f"linux-{'arm64' if arm else 'x64'} {end.replace('appimage', 'AppImage')}"
    if end in (".exe", ".msi"): return f"windows-{'arm64' if arm else 'x64'} {end}"
    if end in (".apk", ".aab"): return ("wear-arm64 .apk" if end == ".apk" else "wear .aab") if "wear" in n or "watch" in n else f"android-arm64 {end}"
    if end in (".zip", ".xpi"): return "web .zip" if "wasm" in n else "extension firefox .xpi" if end == ".xpi" else "extension chrome .zip" if "chrome" in n else None
    return f"mac {end}"


def grown(rows):
    vs = sorted({r[0] for r in rows} - {"released"}, key=key)
    if not vs: return []
    out = []
    for (v, p, w), (b, _, why) in rows.items():
        before = [x for x in vs if key(x) < key(v) and (x, p, w) in rows]
        if v != vs[-1] or not before: continue
        was = rows[before[-1], p, w][0]
        if b > was * (1 + GROWN / 100) and not why: out.append(f"{p}, {w}: {num(was)} in {before[-1]}, {num(b)} in {v}, {100 * (b - was) / was:+.1f} %: say why (release/sizes.py why), or make it smaller")
    return out


def main(a):
    rows = read(); how = a[0] if a else ""
    if how == "measure" and len(a) > 2:
        if not re.fullmatch(r"\d\d\.\d+", a[1]): sys.exit("sizes: VERSION is YY.BUILD")
        for f in map(Path, a[2:]):
            p = platform(f)
            if not p: continue
            inside = files_of(f); got = {"package": sum(inside.values()) if f.is_dir() else f.stat().st_size}
            if inside and not f.is_dir() and not p.startswith(("extension", "android", "wear")): got["installed"] = sum(inside.values())
            big = max((s for n, s in inside.items() if re.search(r"(vulti[^/]*|libapp\.so|libvulti_\w+\.(so|dylib)|demo\.wasm|libvulti_ffi\.so)$", n) and not n.endswith((".js", ".png", ".icns"))), default=0)
            if big and not p.startswith("extension"): got["program"] = big
            for w, b in got.items():
                old = rows.get((a[1], p, w), [0, "", ""]); rows[a[1], p, w] = [b, old[1], old[2]]; print(f"{a[1]}  {p:32}{w:10}{b:>12,}")
        write(rows)
    elif how == "put" and len(a) in (5, 6) and a[4].isdigit(): rows[a[1], a[2], a[3]] = [int(a[4]), a[5] if len(a) == 6 else "", rows.get((a[1], a[2], a[3]), [0, "", ""])[2]]; write(rows); read()
    elif how == "why" and len(a) == 5: rows[a[1], a[2], a[3]][2] = a[4]; write(rows)
    elif how == "table": write(rows)
    elif how == "check":
        bad = grown(rows)
        if not MD.is_file() or MD.read_text() != table(rows): bad.append("sizes.md is not what sizes.tsv says: release/sizes.py table")
        for l in bad: print(f"sizes: {l}")
        print(f"sizes: {len(rows)} sizes, {len(bad)} wrong"); return bool(bad)
    else: print(__doc__, file=sys.stderr); return 2


if __name__ == "__main__": sys.exit(main(sys.argv[1:]))
