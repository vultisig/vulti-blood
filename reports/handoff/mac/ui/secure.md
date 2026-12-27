# For the Mac agent: secure field, shown secrets, concealed copies (topic secure)

Blood's toolkit on the branch `vulti/ui-secure` of vultisig/blood; `vulti/ui-all` and `vulti/ui-a11y` are merged into it. **Step 2 ran on a Mac on 2026-12-27** (`secure-mac.md`): 44 of 44 with one line of the script
mended, which is now in it; the search found one copy of a revealed password, so the kerning stays. Not run there: what came after `be6544f2` (part 4, step 13, and the key text below), and part 3. On Linux the
Blood side compiles for arm64 macOS. Of the Objective-C, `a11y_mac.m` ran over a stand-in for AppKit, `secret_mac.h` passed clang's syntax check against hand-made
declarations, and `shell_mac.m` was compared with the version before by the errors that a missing SDK gives. `shell_mac.m`'s event pump ran over the
same stand-in with several keys waiting (`linux.sh keys`). Of the newest change but one (a revealed field is shaped as
one line), `secret_text_mac.h` and `copy_label` in `metal_mac.m` ran over a stand-in for CoreFoundation; the changed lines of `ui_metal_field_offsets` were only read.

**Safe to run:** the probe opens one window, takes the front for about 40 seconds and types into itself. It makes its own random test text, copies only to a pasteboard of its own
name, and uses no network, vault or keychain. While its secure field has the focus, no other program sees the keyboard; that ends with the probe.

## 1. Does Apple's compiler take it?

```sh
git clone --branch vulti/ui-secure https://github.com/vultisig/blood ~/blood-secure && cd ~/blood-secure
for f in shell_mac a11y_mac metal_mac; do xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Werror -fsyntax-only pkg/ui/mac/$f.m; done     # must print nothing
unset BLOOD_STD_STORE        # std comes from this checkout: it has two new functions
blood test pkg/ui/mac_smoke_tests.blood pkg/ui/mac_shell_tests.blood
blood test pkg/ui/secret_tests.blood pkg/ui/measure_text_tests.blood pkg/ui/secret_guard_tests.blood pkg/ui/window_host_tests.blood std/rt/trap_wipe_tests.blood
```

`blood` must be the **fork's** compiler (`reports/fork/build-macos.md`; 0236ff9a will do, the compiler itself did not change). An error is most likely in
`pkg/ui/mac/secret_mac.h` or beside the word "secret": send its full text. `mac_smoke_tests` now also says whether a
revealed secret has the pixels and caret stops of ordinary text and is shaped anew each frame. `secret_residue_tests` passes on a Mac without testing anything; step 2 has the memory search.

## 2. The probe, without a person

```sh
cd ~/blood-secure && blood build --std-store ~/blood-secure-std     # some minutes; the old store lacks the two functions
export BLOOD_STD_STORE=~/blood-secure-std BLOOD_SRC=~/blood-secure
cd <vulti-blood>
blood/ui_secure/probe.sh build
blood/ui_secure/probe.sh check
```

The terminal needs Accessibility. No other program may hold secure input: quit password managers, and turn off Secure Keyboard Entry in Terminal. Use the ABC or
U.S. keyboard layout for the accent line. It must end with **`all passed`**. What the lines prove:

| Lines | |
|---|---|
| secure input on, off, on again | on only while the field has the focus in the key window |
| typed letters arrive; an accent | keys are looked up in the layout; dead keys work |
| one copy in memory; a lock leaves nothing | UTF-8 and UTF-16, all writable memory of the process |
| concealed, transient, marked; gone after its time; something copied since is left alone | the pasteboard |
| after the trap: no copy, secure input off, no guard left | the clean-up does not depend on the program |
| the editor | a secret of several lines: Enter, arrows by row, the rules of the field |
| 300 letters at once | the shell takes one key for each turn of its loop; **send the time printed** |
| typed right behind a Tab | keys that were already waiting go to the secure field, not to the input method |

If "one copy" gives more than 9 pieces, or UTF-16 is not 0, that is a finding, not an error of the script: send the number. **The two lines that matter most are
"revealed: still the one copy" and "dots again: still the one copy":** the whole password now passes through Core Text, and only they tell whether it keeps a copy.

The pictures are in `target/ui-secure`: `shown.png`; `editor.png`, two rows of a monospaced face with the caret in the first and nothing cut; `revealed.png`, where the caret must stand where the text ends and no character may be cut; `kerning.png`, with one word
in the plain field and in the revealed one: both must be equally wide, letter over letter.

Size: `strip -x target/ui-secure/uisec` and give it.

## 3. With a person

`blood/ui_secure/probe.sh look`, ten minutes at most, test words only:

1. Type with a real keyboard, hold a key down, use Option for accents. Nothing but dots may appear, and no accent panel.
2. Choose a Japanese or Chinese input method, then type in the password field: Latin letters, no candidate window. In Name beside it the method works as before.
3. Switch to another program while the password field has the focus, and type there: it must work.
4. VoiceOver (Cmd+F5): the field is a "secure text field" named Password, with no content and no number of characters. With Show on, only "Your password" is read; after "Let it be read out", the text.
   The same with "Several lines" on: "Your password, in lines", and its line breaks.
5. Paste into the field. macOS may ask whether the probe may read the pasteboard: say if it does, and with which macOS.
6. Copy, then look in a clipboard manager if there is one: it must not be listed. `look` too uses the private pasteboard; for the real one start
   `target/ui-secure/uisec` by itself, and copy only the test word.
7. Copy, then force quit the probe from the Activity Monitor: `target/ui-secure/look board vulti-ui-secure-probe` says 0 characters.

8. In Name, hold down E until the panel with accents opens, and pick one with a digit and once with the mouse; then go on typing. The accent takes the place of the letter, and nothing is lost
   or doubled. This panel runs an event loop of its own, which nothing on Linux could show.
9. With a real Japanese or Chinese input method in Name: type a sentence fast, choose from the candidate window with arrows, digits and the mouse, press Enter, then Tab and a test word at once.
   Composition must not break off, and the candidate window must not show anything of the test word.
10. Choose a command from the menu bar with the mouse and type at once. Drag a slider or scroll while typing: motion stays smooth.
11. In Name, in the revealed password and with "Several lines" on: drag over text with the mouse, press with Shift, click twice and three times, and go by word with Option and the arrows. In the
    editor drag past the last row. Compare with any text field of macOS. This is new in every field of the toolkit, and no Mac has seen it.
12. Click into Name and type fast, Tab and a word without a pause, again and again: every letter lands where it belongs. Then hold an arrow key and scroll: as smooth as before.

13. Accessibility strings and labels are now made by an allocator that overwrites them when they are freed (`utf8_slice`, `copy_label`, the paragraphs). Scroll a long list and turn VoiceOver on:
    as smooth as before, and nothing missing. If not, say so: it is one line each to take back.

## 4. What is left after Lock, in the Swift app and in the Blood one

`blood/ui_secure/left.c` counts known texts in a running program and prints counts only. It refuses an installed app. **Test vaults only, never the owner's.** It was tried on Linux, against a count
by other means; its macOS half was only written.

```sh
cc blood/ui_secure/left.c -o left && codesign -s - --entitlements blood/ui_secure/left.entitlements left
printf 'password\tTest-1!amber lamp\nnotes\tfirst note é ✓\nusername\tada@mail.example\n' > texts      # in no script of the run that is searched
sudo ./left <pid> "<path of its program>" < texts
```

- The Swift app: `first-build-probe-3/build.sh` and `run.sh`, as they are (sandbox, test vault). The scripts are those in `blood/ui_app/leftovers.py`: the first run makes the login; of the second, take
  `OPEN` and `LOOK` with `press Copy password` left out, then `press Lock`, `wait locked 5`, and `sleep 30` in the place of `hold`. Its `tree` and `press` keep copies of what they read in the program itself:
  leave `tree` out, and search a run that a person drives with the mouse as well, if there is one.
- Search three times: open, 2 seconds after Lock, 25 seconds after. The first must find all three texts, or the search is not working.
- Then the Blood app's window the same way. Send both tables. There is no target for the Swift: its numbers say what "at least as good" means.

## 5. Texts from programs that type for a person

A secret field looked only at an event's key code, so a program that posts texts under key code 0 gave a row of `a` (`screens-mac.md`, finding 3). Now the event's text counts where it is not what
the key types. `probe.sh check` has two new lines for it, "typed by a program, with no key codes" and "typed by a program: the one copy": 46 in all.

- Please also post as `screens-mac/drv.m` does (`type`), into the password of the app or the probe: the field must hold the text, not twelve `a`.
- And beside it, the same events into an `NSSecureTextField`, if you have one at hand: that it inserts the text is known from how AppKit works, it was not looked at.
- With a person: a password manager's "type" command, dead keys by hand (Option+E, E), and one layout that is not Latin.

## 6. The notes editor (toolkit 2eacf760 or later)

`v.rich_editor`: what it does and what was measured on Linux is in `reports/ui/notes-editor.md`. None of its Mac code has run: it was compiled for macos-arm64 up to Apple's linker.
New there: six font slots in `metal_mac.m`, the text area in `a11y_mac.m`, `window/areas.blood`, which tells it the texts.

```sh
(cd "$BLOOD_SRC" && blood test pkg/ui/rich_tests.blood pkg/ui/rich_a11y_tests.blood pkg/ui/secret_residue_tests.blood)      # 15, 7 and 10
BLOOD_SRC="$BLOOD_SRC" sh blood/ui_secure/notes_window.sh target/notes-window                  # the terminal needs Accessibility and Screen Recording
```

The second opens a window with a made-up note, asks it what a screen reader asks (`ax.txt`: 5 PASS lines and `all passed`), takes `screen.png` and closes it. Please send both, and say:

1. In the picture: slanted, bold, and bold slanted words differ; `code` is monospaced; ticks, dots, the rule and the bar of the quotation are there; Chinese and the emoji are not boxes.
   Is the space above "A heading" the same as in the Swift page? Ours adds it there; TextKit may leave it out at the top.
2. Then start `target/notes-window/notes` and type: Enter in a list goes on with it, Backspace at its start takes the mark away, a click on a box ticks it, Cmd+Z undoes, accents and a Japanese
   input method work inside a bold word, and the candidate window stands at the word.
3. VoiceOver: "text area", by letter, word and line; the marks are read as in the Swift. Its cursor stands at the words, also after scrolling. VoiceOver cannot move our caret yet
   (`setAccessibilitySelectedTextRange:` is not there).
4. With VoiceOver on, open a sheet over the note in the app, close it, and read the note: all of it is there at once. Then Lock with the sheet open, and search the memory as in part 4.
5. Hold a key down in a long note beside the Swift editor: which of them is smoother? A figure for both, if your tools have one.

## 7. Copying a revealed secret by hand (the toolkit commit named in the queue)

Tests only on Linux, which has no guarded clipboard: there a copy is refused. In the app, once it calls `let_copy` (`reports/ui/secure-for-screens.md`), with a test password:

1. Reveal it in the form, select a part with the mouse, Cmd+C, paste into another program: that part. Behind dots Cmd+C and Cmd+X do nothing.
   Cmd+X in the revealed field: the part goes, and can be pasted. In `NSPasteboard` the copy has the types `org.nspasteboard.ConcealedType` and `TransientType` beside the text.
2. The same with a key of several lines on an item's page: no caret, no change by typing or Cmd+V, and the selection shows across lines.
3. A clipboard manager does not list the copy, and it is gone after a minute.

## 8. After the findings of secure-mac-2.md (the same toolkit commit)

1. The table of posted events again: "with an emoji, a unit each" and "with U+F8FF" must now hold 10 of 10. Beside them: a unit each of U+E000; a first half alone, then letters: the half is lost, the
   letters are not. By hand: Option+Shift+K.
2. "One event for the whole text", then Lock: is the UTF-16 copy on the stack gone? After each such key the field now overwrites the 64 KiB of stack below it. If a copy is still there, please say on
   **which thread's** stack: the system's own event thread is out of reach.
3. The note after a sheet: VoiceOver or `notes_ax` finds the whole text at once.

**What is still left out of a typed secret**, and nothing says so on the screen:

| | Who meets it | What is lost | `NSSecureTextField` |
|---|---|---|---|
| Half a character (a surrogate) whose other half never comes | a program that posts broken text; no keyboard and no paste makes one | that half, which is no character | not known: please post one alone, then letters |
| U+F700 to U+F747 | a program that posts these as text. On a keyboard they are what AppKit reports for arrows, F-keys, Home and the like | the character. A password that has one, made elsewhere, can still be pasted | not known: please post U+F716 as text |

If `NSSecureTextField` keeps one of them, say so: then ours is to do the same.

## 9. What the fields cost, on both sides (decision 45)

Same Mac, nothing else running, each three times. What Linux could measure is in `reports/ui/secure-cost.md`.

```sh
BLOOD_SRC="$BLOOD_SRC" sh blood/ui_secure/linux.sh cost      # plain, secret, secret_editor: no window, so without shaping and drawing
BLOOD_SRC="$BLOOD_SRC" NOTES_OF=real sh blood/ui_secure/linux.sh notes
swiftc -O blood/ui_secure/cost/appkit.swift -o target/appkit && target/appkit      # NSTextField, NSSecureTextField, NSTextView, in a window
```

The two sides are **not alike**: ours lack the window, AppKit's lacks the Markdown. For a fair pair, hold a key in the notes window (part 6) and in the Swift app's note with the same text, and take both programs' CPU time and
memory (`footprint <pid>`). `appkit.swift` was never compiled: no Mac here.

## 10. A lock that nobody sees (from the review of motion, `reports/ui/motion-secure.md`)

Reveal a test password in the app. Cover the window with another program's, let it lock by itself, bring it back, and film the first moments: does the password show, for however short? The same with the window minimised, and
look at its small picture in the Dock and in Mission Control after the lock. Then the same in the Swift app.

## 11. Whose is the copy on `com.apple.NSEventThread`? (after secure-mac-3.md)

A password that ONE event brings leaves a UTF-16 copy on that thread's stack. Made-up passwords only. With `secure-mac-3/post.m` (mode `all`), `field.m` of `secure-mac-2/` and `blood/ui_secure/left.c` with
`secure-mac-3/left-thread.diff`: search before, while held, and 2 s and 25 s after the field was emptied, three runs each. For every hit the thread's name.

| | Program | What gets the event | What it tells |
|---|---|---|---|
| a | `field.m`, an `NSSecureTextField` alone in a window | that field; then empty it (`cleartext`) | whether Apple's own field leaves the same |
| b | the secure probe | nothing: no field has the focus | whether it is there before any code of ours has the text |
| c | the secure probe | the secret field, by Cmd+V from the probe's own test pasteboard | whether a paste leaves one (a paste is no event with a text) |
| d | the secure probe | as in run 3; then, before the search, 20 more keys of one letter each, and once more one event with 20 spaces | whether later keys, or only a later long one, write over it |

The Swift app's own field, as asked: the experiment's build with a test vault, never an installed app; `left.c` refuses those.

## Known limits

- The system's own copies cannot be wiped: the key event, the pasteboard server's copy, single glyphs in the text caches, a string that VoiceOver asked for, and the text of an event that a program
  posted: a text of several characters at once is a string of the system's, one a key is not.
- Memory is wiped, not locked. It can be written to the swap file, which macOS encrypts.
- When the app leaves its loop for more than 240 turns with a change of focus still due, keys come again, one a turn, past the input method: plain letters, no composition.
- A revealed field is one shaped line. The strings made for Core Text are wiped when they are freed; what Core Text allocates for itself while it shapes is freed unwiped, and
  gets overwritten when it is reused. The search in step 2 looks for it. If it finds any, the way back is one line: `secret_stops` in `pkg/ui/text/measure_cache.blood`
  answering `false` sets the characters one by one again, without kerning.
- While a password is revealed, its picture and the positions of its glyphs are in graphics memory, as those of any text. They are overwritten by later frames, not wiped.
