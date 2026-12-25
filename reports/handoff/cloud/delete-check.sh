#!/bin/bash
# delete-check.sh <vulti clone> <base> <deletion tip> : reads that the deletion branch only deletes. Compiles nothing.
# Prints what a person must read (the added lines), and exits 1 on a leftover name or a damaged Xcode project.
set -uo pipefail
V=$1 B=$2 D=$3 bad=0
echo "== files"; git -C "$V" diff --stat=140 "$B" "$D"
echo "== must be empty: changes to the core, bindings, or the desktop's and engine's tests"
o=$(git -C "$V" diff --stat "$B" "$D" -- crates bindings desktop/src/test android/engine-test); echo "$o"; [ -z "$o" ] || bad=1
echo "== must be empty: names that went"
git -C "$V" grep -nE 'AgentMCPBefore|AgentMcpBefore|AgentRotations?Before|RustCore\.agent|agentNote(Line)?Max|mayFill|weakestFirst' "$D" -- apple desktop android docs && bad=1
echo "== read these: every line added"
git -C "$V" diff -U0 "$B" "$D" -- . ':!*.pbxproj' | grep -E '^\+($|[^+])'
echo "== Xcode project"
python3 - "$V" "$B" "$D" <<'P' || bad=1
import collections, os, re, subprocess, sys
v, base, tip = sys.argv[1:]
git = lambda *a: subprocess.check_output(['git', '-C', v, *a], text=True)
load = lambda r: git('show', f'{r}:apple/Vulti.xcodeproj/project.pbxproj')
s, bad = load(tip), 0
objects = set(re.findall(r'^\t\t("?[\w-]+"?) (?:/\*.*?\*/ )?= \{', s, re.M))
used = set(re.findall(r'\b[0-9A-F]{24}\b', s)) | set(re.findall(r'"TEMP_[\w-]+"', s))
listed = {p for p in re.findall(r'path = "?([^;"]+\.swift)"?;', s) if '/' not in p}
there = {os.path.basename(f) for f in git('ls-tree', '-r', '--name-only', tip, 'apple').splitlines() if f.endswith('.swift')}
lines = lambda r: collections.Counter(re.sub(r'TEMP_[0-9A-F-]{36}', 'TEMP', load(r)).splitlines())
a, b = lines(base), lines(tip)
for what, x in (('ids without an object', used - objects), ('listed, no such file', listed - there), ('files not listed', there - listed),
                ('lines added', list((b - a).elements())), ('lines removed that name no Before file', [l for l in (a - b).elements() if 'Before.swift' not in l])):
    print(f'{what}: {len(x)}', sorted(x)[:5]); bad |= bool(x)
print('lines removed:', sum((a - b).values()))
sys.exit(bad)
P
echo "bad=$bad"; exit $bad
