# The app's screens for a screen reader and the keyboard: what is wrong, and how to mend it

For the groups A to D. What the Swift app gives: `reports/ui/a11y-app-spec.md`. The toolkit's calls: `reports/ui/a11y.md`.

**By the check: 0 faults on 122 screens** at 882da3a0 (2026-12-27), and the list of known ones is empty. By walking the new sheets with the keyboard: the four below.
**No hidden password, card number, one-time setup key or vault name is told, by text or by length, where it is typed in the secure field or masked.** The one exception is the first row.

```sh
blood/ui_app/a11y.sh <workspace>                    # each fault: group, file, screen, what
blood/ui_app/a11y.sh <workspace> trees "a login"    # what a reader is told, as text
blood/ui_app/a11y.sh <workspace> known              # after mending: the list of known faults anew
```

`test.sh` runs it too. It fails only for a fault that is **not** in `tests/a11y_known.blood`; mended ones it names, and their lines go. A new screen: one line in `SCREENS`
and one in `bring` (`tests/a11y_tests.blood`), and its names in `tests/a11y_spec.blood`. In a test of your own: `app.a11y.faults(mut w, ["the secret"])`.

## What is left: the Settings sheet and the alerts, walked at 882da3a0

| Who | Fault | Seen | Mend |
|---|---|---|---|
| done | Escape and Return did nothing in the Settings sheet and on its pages | landed 8f7877d5: Escape goes one page back or closes, Return is Done on the first page | `screens/entry.blood`, `tests/a11y_paths.blood` |
| **A, B, D** (C: a word for one line) | A box that comes over the window and has no name: 26 of the 122 screens, and seven boxes that the sweep does not open. A reader says "dialog" and then has to look | the sweep with `names-check.patch` | patches, below |
| **the toolkit, mine** | A sheet or an alert takes the cursor from the field behind it, and nobody gives it back: Search after Settings, Username after "Enter setup key" and Escape. AppKit gives it back | the walk | in the toolkit (`vulti/ui-a11y`), for what lies under a shade. **Not for "Enter setup key"**: its sheet takes the form's place, the form is not drawn meanwhile, and its fields are new ones after; there only the app could ask for the cursor. Small |

**Good:** each box is alone in the tree, with the shade as no element; over the sheet the alert alone; Tab goes round in it; the alert's name and text come first; Escape closes the alert and not the sheet; Return deletes, exports and removes nothing
in the nine questions that `question` asks (all nine are destructive in the Swift too).

The test of the walk: `blood/ui_app/tests/a11y_paths.blood`.

**The names of the boxes, by owner** (`mac/ui-probes/a11y/app/`, against `blood/ui_app` at 82c4fbab). Each patch stands alone; with all of them no box is without a name, 490 of 490 fast tests pass and it builds. Nothing changes on the screen, and all words but one (D's question about a new site, which its title has already) are in the app's tables.

| | Patch | Where | Landed |
|---|---|---|---|
| A | `names-A.patch` | `entry.blood`: `over` says the name of every page in the Settings sheet (9 screens of A, B, C and D at once), `sheet` names the three that show no title, `panel` takes a name; `way_in.blood`: the big code. And C's `inbox.blood`, one word, as `panel` wants a name now | |
| B | `names-B.patch` | `camera.blood`, `split_codes.blood`, `member_codes.blood`, `pictures.blood` (the gallery) | |
| D | `names-D.patch` | `d_agent.blood` (`agent_panel` takes a name), `d_bots.blood`, `d_browsers.blood`, `d_help.blood` (help, Error), `d_ssh.blood`; `d_bots_tests.blood` looks for the title and would find the box | |
| me | `names-check.patch` | `tests/a11y.blood`: a box without a name is a fault. Last, when the three are in | |

**Good as they are:** D's code and progress pages for a new key, the bots' pages, B's notes page and its twelve tools, the pages of reused and weak passwords, C's pages for sharing with a person, and the helper's Scan
page but for the camera's name. Tab, Return, Escape and the secrets hold on all of them. Escape closes the camera and leaves the form.

**Mended in the toolkit besides:** on the Mac a radio button that is only marked *selected* told the value 0, which reads as "off". That was so for "Passwords | Files", and would be for the new pill.

### The changed rule: the pill may say the vault's name

Reviewed on `helper/decoy` at 9fa1532e, with four wrong copies. **Fine to take:** the name as plain text beside the segment is caught, and so is the name in the title. Two gaps, both small:
- **the name on two segments passes.** Count them: exactly one radio button may say it;
- **a shortened name as text ("blood test o…") passes.** The pill shortens it, so this can happen. Look also for the name's first eight letters outside that one button.

The branch does not merge into main: `list.blood`, `with_me.blood` and `state.blood` conflict.

## Mend these first

| Who | What | How | Lines |
|---|---|---|---|
| **B** | A private key or a note's secret, once "Reveal to edit" or Reveal is pressed, is in the declaration and the tree as plain text: `lines_row` and `secret(.., lines: true)` go round the toolkit's store. The Swift shows it there too, but its text is not kept in our own unwiped buffers | the form: `v.secret_editor`; the page: `v.secret_lines(.., spoken: true)`, which the reader then reads out. **Each alone in a `v.scroll` of a fixed height** (12 lines at most, as the Swift), or what lies below it tells how many lines it has. The check demands both | 2 |
| done | A button that is off is a button | `look.button` | 0 |
| done | Tab stops once at each secret field and row, and not at the lists | `v.no_tab_stop()` after an `on_input` that only passes keys or the wheel on | 0 |
| done | What is typed into without the secure field is a text field, by its prompt, with its text where it shows anyway | `secret()`: `v.describe_role(.TextField)`, which the toolkit takes since 753ed0 | 0 |
| done | Menus are pop-up buttons, their items menu items; B's "Move to" and a card's network, D's "For" are left | `look.menu_icon`, `menu_item` | 0 |
| done | The cursor is in the first field of a screen, once | `App.first_field` in `state.blood`: a new screen with fields gets a line there | 0 |
| done | Return presses Save, Add or Done in a sheet, never a Delete. It also did nothing in every secure field: a key comes to the field with the focus, not to the box round it | `sheet_buttons`; `on_key` at the field itself in `secret()` | 0 |

## The rest

| Who | What | Swift |
|---|---|---|
| A | a site's page: no sign and no word for a login's 2FA code. The list itself has none in the Swift either | VaultViews 2563 |
| A | the link's line at the foot is text and no button | VaultViews 616 |
| done | the list by keys: up, down, page up and down, Home, End; the row is scrolled into sight; Return and Space open it. **Kept on purpose, difference 14:** on the Mac the Swift's list is a grouped `Form` (VaultViews 485 to 489), where none of these keys but Space does anything (measured: `reports/handoff/mac/ui/reference-mac.md`, entry 28) | `App.row_after`, `show_line` in `list.blood` |
| A | not there yet: another picture, the link's line at the foot | in the table |
| B | the icons Rename, Delete, Move to beside a row do not say of what; stand-ins for the context menu: `v.on_action(ui.ACT_SHOW_MENU, ..)` | VaultViews 450, 816 |
| D | the agent's three times are buttons with "✓" in the name: `v.describe_radio(on)` | AgentViews 80 |

## What the check does, and what it cannot

- Seven kinds: no name; no role; read twice; never reached by Tab; Tab out of order; a secret's text or a run of dots that is not one of the Swift's fixed ones; the start, Return and Escape. And 90 lines
  of the Swift's.
- 53 wrong copies of the screens (`tests/a11y_broken.sh`). The four newest were run on 2026-12-27 and caught; the others were not run again after the change of the check.
- **Order:** Tab follows the order of reading on all screens.
- **Not looked at:** photos, the asks for a code and for an SSH key, help sheets with their text, AutoFill's panel. English alone. What macOS makes of the tree is for the Mac.
- A secret revealed on purpose is spoken, as in the Swift.
