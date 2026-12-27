# The app's screens for a screen reader and the keyboard: what is wrong, and how to mend it

For the groups A to D. What the Swift app gives: `reports/ui/a11y-app-spec.md`. The toolkit's calls: `reports/ui/a11y.md`.

**14 faults on 119 screens** at a2aa8a89 (2026-12-27); 36 of the screens are new to the check. By group: **A 2, B 5, C 1 (seen on two screens), D 5**; the lists are below.
**No hidden password, card number, one-time setup key or vault name is told, by text or by length, where it is typed in the secure field or masked.** The one exception is the first row.

```sh
blood/ui_app/a11y.sh <workspace>                    # each fault: group, file, screen, what
blood/ui_app/a11y.sh <workspace> trees "a login"    # what a reader is told, as text
blood/ui_app/a11y.sh <workspace> known              # after mending: the list of known faults anew
```

`test.sh` runs it too. It fails only for a fault that is **not** in `tests/a11y_known.blood`; mended ones it names, and their lines go. A new screen: one line in `SCREENS`
and one in `bring` (`tests/a11y_tests.blood`), and its names in `tests/a11y_spec.blood`. In a test of your own: `app.a11y.faults(mut w, ["the secret"])`.

## The fault lists of 2026-12-27

The older 83 screens, A's grouped column among them, had one fault, a known one. The rest comes from the new screens and from two new questions of the check.

| Who | Where | What | How |
|---|---|---|---|
| **A** | the picture key | "Choose another picture" is not there (EmergencyViews 275) | known |
| **A** | the picture key, `way_in.blood` 407 | the picture is a group with "Picture" as its *value* and no name; macOS may not say it | `v.describe_name(..)` in the place of `v.describe(0, ..)`; or `v.describe_role(.Label)` behind it, as elsewhere |
| **B** | the camera's sheet, 4 screens, `camera.blood` `draw_eye` | the picture is called by the sheet's title, so the title is read twice | leave the name out, or call it "Camera" (a new word). **The helper's Scan page has the same** |
| **B** | a note's menu | "Show in decoy" is not there (NoteEditor 1230) | comes with the branch `helper/decoy` |
| **C** | Settings, `devices.blood` 49 | a device's row is a group with a value and no name | `v.describe_combined()` and `v.describe_name("${d.name}, $when")`, as `joining.blood` has it |
| **D** | Settings, `d_cosign.blood` 75 | a co-signer's row: the same | the same |
| **D** | Export emergency key, a code | after "QR code" is pressed the cursor is not in "Passphrase" (EmergencyViews 52) | a line in `App.first_field`, or focus on `KeyKind` |
| **D** | Export emergency key; a bot's ask (3 lines of the list) | "Picture", "QR code", "1 day" are buttons and not radio buttons | **nothing: mended in the toolkit** (`ui.kit.segments`); goes when the pin moves |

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
