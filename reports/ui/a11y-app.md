# The app's screens for a screen reader and the keyboard: what is wrong, and how to mend it

For the groups A to D. What the Swift app gives: `reports/ui/a11y-app-spec.md`. The toolkit's calls: `reports/ui/a11y.md`.

**99 faults on 73 screens** of main at b81318eb: A 76, B 16, C 2, D 5. (The table below is of the first run, with 118.) Most are few causes many times: the seven rows under "Mend these first" are 89 of them.
**No hidden password, card number, one-time setup key or vault name is told, by text or by length, where it is typed in the secure field or masked.** The one exception is the first row.

```sh
blood/ui_app/a11y.sh <workspace>                    # each fault: group, file, screen, what
blood/ui_app/a11y.sh <workspace> trees "a login"    # what a reader is told, as text
blood/ui_app/a11y.sh <workspace> known              # after mending: the list of known faults anew
```

`test.sh` runs it too. It fails only for a fault that is **not** in `tests/a11y_known.blood`; mended ones it names, and their lines go. A new screen: one line in `SCREENS`
and one in `bring` (`tests/a11y_tests.blood`), and its names in `tests/a11y_spec.blood`. In a test of your own: `app.a11y.faults(mut w, ["the secret"])`.

## Mend these first

| Who | What | How | Lines |
|---|---|---|---|
| **B** | A private key or a note's secret, once "Reveal to edit" or Reveal is pressed, is in the declaration and the tree as plain text: `lines_row` and `secret(.., lines: true)` go round the toolkit's store. The Swift shows it there too, but its text is not kept in our own unwiped buffers | the form: `v.secret_editor`; the page: `v.secret_lines(.., spoken: true)`, which the reader then reads out. **Each alone in a `v.scroll` of a fixed height** (12 lines at most, as the Swift), or what lies below it tells how many lines it has. The check demands both | 2 |
| **A** | A button that is off is plain text | `look.button`: after `v.describe(ui.DISABLED, "")` add `v.describe_role(.Button)` | 27 |
| **A**, D | Tab stops twice at each secret field, each row of the list and the lists themselves, first where nothing can be pressed: whatever has `on_input` is a stop | `v.no_tab_stop()` after `on_input` in `fields.blood` (only where the secure field is in it), `list.blood` (`pressed_row`, `draw_lines`), `d_agent.blood`. **Needs `vulti/ui-a11y` 1c957eed in the pin** | 26 |
| **A** | What is typed into without the secure field has no role: a reader hears "group" | the end of `secret()`: `v.describe_role(.TextField)`. Its prompt then need not be read as text: `v.decorative()` on it | 15 |
| **A** | Menus are plain buttons | the button: `.describe_role(.PopUpButton)`; `menu_item`: `.describe_role(.MenuItem)`; with `system`'s native menus this goes by itself | 10 |
| **A**, C | The cursor is not in the first field of a screen | `c.focus(s.field_id(NAME))` where the screen is set. The Swift does it on six of these | 6 |
| **A**, B, C | Return does not press Save, Add or Done in a sheet | `v.key(.Enter, ui.Mods {}, msg)` in `sheet`, only while the button is on | 4 |

## The rest

| Who | What | Swift |
|---|---|---|
| A | list row: no word for its passkey, nor for its 2FA code | VaultViews 439, 2563 |
| A | group row: no hint that it folds; the link's line at the foot is text and no button | VaultViews 351, 616 |
| A | mode switch: two buttons, there two radio buttons: `v.describe_radio(on)` | VaultViews 2455 |
| A | rows below the last one in sight: no key goes there. Arrow keys that call `list.reveal(row)` and move the focus | a `List` scrolls by keys |
| A | not there yet: help (?), the version, + on the locked home, Inbox, Import Codes and How to import in the menu, Open site, the bars of use, another picture | in the table |
| A | locked home: a card's number is ten dots, there "•••• 1111" | RootView 1381 |
| A, B | a QR code and a joining step are a "group": `v.describe_image(name)`, `v.describe_combined()` with `v.describe_name(..)` | Common 107, RootView 635 |
| B | the icons Rename, Delete, Move to beside a row do not say of what; stand-ins for the context menu: `v.on_action(ui.ACT_SHOW_MENU, ..)` | VaultViews 450, 816 |
| D | the agent's three times are buttons with "✓" in the name: `v.describe_radio(on)` | AgentViews 80 |

**In A's `Walk.outside`:** it compares `n.x` with the window, but a node's place is counted from its parent's corner. Take `w.scene.rect_of(ui.Id { bits: n.id })`, as
`layout.blood` and `d_agent_tests.cut_off` do. As it is it can miss what is cut off.

## What the check does, and what it cannot

- Seven kinds: no name; no role; read twice; never reached by Tab; Tab out of order; a secret's text or a run of dots that is not one of the Swift's fixed ones; the start, Return and Escape. And 90 lines
  of the Swift's.
- Eleven wrong copies, each caught (`tests/a11y_broken.sh`).
- **Order:** Tab follows the order of reading on all 70 screens, but for the double stops.
- **Not looked at:** photos, a file's page, the note editor, the scanner, Inbox, asks for a code: not on main. English alone. What macOS makes of the tree is for the Mac.
- A secret revealed on purpose is spoken, as in the Swift.
