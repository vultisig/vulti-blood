# The toolkit's secure part on a Mac (queue entry 16, the scripted check)

2026-12-27, 02:07 to 02:12 +04, the Mac session. Apple M5 Max, macOS 26.6 (25G72), Xcode 27.2, Apple clang 21.0.0.
Toolkit: vultisig/blood `vulti/ui-all` at `be6544f2`, not changed. vulti-blood main at `28499ba3`, nothing of it mended.
Blood: the fork's v0.0.23 (`#a6b7e1c4`), with a std store built from this branch in a scratch folder (384 files, 7 s).
Keyboard layout: Australian. Nobody at the keyboard. By the task's notes a keychain password window and a question about
access to other apps' data were on screen; neither was touched. NOT pushed.

## Outcome

- **No compile error:** clang prints nothing for the three files, the tests pass 37 of 37 and 73 of 73, the probe builds.
- **`probe.sh check` as written, twice: 43 `PASS`, 1 `FAIL`, "SOMETHING FAILED", not "all passed".** The one failure is the
  script's, not the toolkit's: macOS's `grep` does not take a repeat count above 255.
- **With that one line mended in a scratch copy: 44 `PASS`, 0 `FAIL`, "all passed", twice.**
- **The two lines that matter most are `PASS` in all four runs:** "revealed: still the one copy" and "dots again: still the
  one copy". Core Text keeps no copy that the search finds: UTF-8 9 pieces, UTF-16 0, each time.
- 300 letters at once: **2501, 2504, 2509 and 2516 ms**, some 8.3 ms a letter.

## The failing line

```
grep: maximum repetition exceeds 255
FAIL all 300 are there: wanted /x{300}([^x]|$)/, got:
```

The tree printed under it holds 300 letters in a row, counted in both runs. The mend (`secure-mac/probe_sh.diff`):

```diff
-    want "all 300 are there" 'x{300}([^x]|$)' "$(tree)"
+    want "all 300 are there" '(^|[^x])x{150}x{150}([^x]|$)' "$(tree)"
```

It is also a little stricter: exactly 300, not 300 or more.

## What the check says

| Lines | Four runs |
|---|---|
| secure input on, off, on again, seen by another program | PASS |
| typed letters; an accent by a dead key | PASS |
| one copy in memory while held, shown, hidden, revealed, dots again, in the editor, typed behind a Tab | PASS, UTF-8 9 and UTF-16 0 each time |
| a lock leaves nothing | PASS, 0 and 0 |
| copy concealed, transient, marked; gone after its time; a later copy left alone; cleared on demand | PASS |
| after the trap: exit 101, no copy, secure input off, no guard left | PASS |

**Crash and kill** (named in the queue entry): the probe's script only traps. The abort and the kill are in
`secret_guard_tests`, which passed here with real processes, but over a file in place of the pasteboard. A kill with the
real pasteboard is point 7 for a person and was not run.

**The clipboard:** `probe.sh` uses a pasteboard of its own name, so the Mac's general clipboard was not touched.

**The pictures** (looked at from the last run; not in the folder, as they show the made-up secret): `shown.png` dots in the
field and the text below it; `editor.png` two rows of a monospaced face, caret in the first, nothing cut; `revealed.png` caret
where the text ends, nothing cut; `kerning.png` both words equally wide, letter over letter, as far as the eye says.

**Size:** 1,594,834 bytes as built, 1,594,866 after `strip -x`: it was already stripped.

## Not run

Section 3 (a person), and `probe.sh look`. `secret_residue_tests`, which by the text tests nothing on a Mac.

## Needs the owner

The points of section 3 of `secure.md` (twelve there; the queue speaks of seven): a real keyboard, input methods, another
program in front, VoiceOver, paste, a clipboard manager, force quit, the accent panel, menus and scrolling, selecting by mouse.

## Files in `secure-mac/`

`check-1.txt`, `check-2.txt` (whole output as written), `check-3.txt`, `check-4.txt` (with the mend), `probe_sh.diff`,
`program-1.txt` (the probe's own words), `compiler-tests-build.txt`. Local paths are replaced; no secret is in them.
