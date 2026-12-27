# The 18 UI requests and drafts 05 and 10, checked again

2026-12-27, for the owner's word of today (decision 47). Not posted from here.

**Checked against** the latest release 0.0.25 (427981f4) and dev fa9bf527, by reading their source; nothing was built or run on them, and nothing on a Mac. Upstream's feature form (`feature_request.md`: Problem, Proposed behavior, Alternatives) is kept; one request to an issue.

**Duplicates:** open and closed issues, 60 searches through GitHub's search. I went by the **titles**. The issues' own texts are closed to this session: an attempt to read them through the search was stopped by its permission rules, rightly, and not repeated.
So where a title says the same thing the draft is dropped, and where only the text can tell it waits for the Mac to read that issue.

**Result: 20 to post, 4 to compare first, 7 drafts or parts dropped.** Dropped because it is asked for already, not because upstream has it, but for one part.

| Draft | Verdict | Now | Why, and what was checked |
|---|---|---|---|
| a11y-1 Tab skips scrolled | **dropped** | | #2242, open: "Let Tab and Shift+Tab scroll the next control into view" |
| a11y-2 roles and actions | **compare first**, narrowed | `a11y-2-actions` | Roles: #352 and #3000, open. Left: actions beyond press. Does either ask for increment and decrement? Then drop |
| a11y-3 unbuilt rows | **post** | `a11y-3-unbuilt-rows` | none found |
| a11y-4 replacement range | **dropped** | | #2937, open: "insertText and setMarkedText ignore replacementRange" |
| render-1 pacing | **compare first** | `render-1-pacing` | #4259, open: frames queue during a drag. If it covers two frames in a refresh, drop |
| render-2 recorder | **post** | `render-2-recorder` | none found |
| render-3 list in a live resize | **dropped** | | #5725, open: "draw every step of a live resize, not only a relayout of the last frame" |
| render-4 motion and surfaces | **split in four, post** | `render-4a` to `4d` | none found. `Style.transition` has a `Curve` type now: the text says so |
| secure-1 secret field | **compare first**, narrowed | `secure-1-secret-text` | #4314, open, asks for the field that hides. Left: a text that can be wiped. If 4314 asks for that too, drop |
| secure-2 clipboard | **post** | `secure-2-clipboard` | none found; #4802 is near. What it says of a program's end is in general terms |
| secure-3 waiting keys | **post**, narrowed | `secure-3-waiting-keys` | Its second half, 16 places for typed text: **dev has it** (the queue grows), 0.0.25 not yet; also #2858. Left: keys behind a change of the focus |
| shell-1 blocks in tasks | **post** | `shell-1-objc-in-tasks` | none found. No branch of ours has it, so none is offered |
| shell-2 panels, reminders | **split in three, post** | `shell-2a` to `2c` | none found. The draft asked for a button label, which is there (`prompt`): taken out. No branch offered |
| system-1 menus | **post**, narrowed | `system-1-context-menu` | Menu bar: #4132. Status item: #169. Both open. Left: a context menu |
| system-2 appearance | **post**, narrowed | `system-2-motion-contrast` | Light and dark: #2553, open. Left: reduced motion, contrast, transparency on macOS (#438 is Windows) |
| system-3 files and links | **split**: dropping files dropped, two to post, one to compare first | `system-3a`, `3b`, `3c` | Dropped files: #166, open. Links (`3c`): #4260, open, asks for files opened from the Finder. If it names links too, drop `3c` |
| system-4 native views | **post** | `system-4-native-views` | none for macOS; #3268 is Android |
| system-5 caret, countdown | **split in two, post** | `system-5a`, `5b` | none found |
| system-6 alerts | **post** | `system-6-alerts` | none found |
| 05 optimized listing | **dropped** | | #658 (IR for libraries) and #411 (with `--opt`), open: as found on 26 December |
| 10 staticlib on Windows | **dropped** | | #354, open |

**For the Mac, before posting**

1. Read #352, #3000, #4259, #4314 and #4260. Add `a11y-2-actions`, `render-1-pacing`, `secure-1-secret-text`, `system-3c-open-links` to `READY` only where the issue does not ask for the same.
2. Look at the issues of the last hours for new ones: upstream gets some hundreds a day.
3. `system-1`, `system-4` and `system-6` name calls (`sh.popup_menu`, `blood_mac_surface_attach`, `Shell.alert`) as proposals.

**Scrubbed:** nothing of the app, no person, no way to misuse anything. "Related" lines name upstream's own numbers. The branch is offered "for reference only"; no merge is asked for.

**Worth a look:** 0.0.24 and 0.0.25 are out, and our fork stands on 0.0.23.
