# The app's screens for a screen reader and the keyboard: what is wrong, and how to mend it

For the groups A to D. What the Swift app gives: `reports/ui/a11y-app-spec.md`. The toolkit's calls: `reports/ui/a11y.md`.

**54 faults on 73 screens** after the first mends: A 37, B 14, C 1, D 2 (99 at b81318eb). Most of them wait for the toolkit: the double Tab stops and the role of a plain field.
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
| done | A button that is off is a button | `look.button` | 0 |
| **A**, D | Tab stops twice at each secret field, each row of the list and the lists themselves, first where nothing can be pressed: whatever has `on_input` is a stop | `v.no_tab_stop()` after `on_input` in `fields.blood` (only where the secure field is in it), `list.blood` (`pressed_row`, `draw_lines`), `d_agent.blood`. **Needs `vulti/ui-a11y` 1c957eed in the pin** | 26 |
| **toolkit**, then A | What is typed into without the secure field has no role: a reader hears "group" | `secret()` calls `v.describe_role(.TextField)` now, and the toolkit ignores it: `declared_role` in `pkg/ui/a11y.blood` has no line for 8, at our pin and at `vulti/ui-a11y` a3dd09d. With `8u32 => .Some(.TextField)` there these go. Its name and, where it is shown anyway, its text are told already | 15 |
| done | Menus are pop-up buttons, their items menu items; B's "Move to" and a card's network, D's "For" are left | `look.menu_icon`, `menu_item` | 0 |
| done | The cursor is in the first field of a screen, once | `App.first_field` in `state.blood`: a new screen with fields gets a line there | 0 |
| done but B's "a network's code" | Return presses Save, Add or Done in a sheet, never a Delete. It also did nothing in every secure field: a key comes to the field with the focus, not to the box round it | `sheet_buttons`; `on_key` at the field itself in `secret()` | 1 |

## The rest

| Who | What | Swift |
|---|---|---|
| A | a site's page: no sign and no word for a login's 2FA code. The list itself has none in the Swift either | VaultViews 2563 |
| A | the link's line at the foot is text and no button | VaultViews 616 |
| A | rows below the last one in sight: no key goes there. Arrow keys that call `list.reveal(row)` and move the focus | a `List` scrolls by keys |
| A | not there yet: help (?), the version, + on the locked home, Inbox, Import Codes and How to import in the menu, Open site, the bars of use, another picture | in the table |
| A | locked home: a card's number is ten dots, there "•••• 1111" | RootView 1381 |
| A, B | a QR code and a joining step are a "group": `v.describe_image(name)`, `v.describe_combined()` with `v.describe_name(..)` | Common 107, RootView 635 |
| B | the icons Rename, Delete, Move to beside a row do not say of what; stand-ins for the context menu: `v.on_action(ui.ACT_SHOW_MENU, ..)` | VaultViews 450, 816 |
| D | the agent's three times are buttons with "✓" in the name: `v.describe_radio(on)` | AgentViews 80 |

## What the check does, and what it cannot

- Seven kinds: no name; no role; read twice; never reached by Tab; Tab out of order; a secret's text or a run of dots that is not one of the Swift's fixed ones; the start, Return and Escape. And 90 lines
  of the Swift's.
- 20 wrong copies of the screens (`tests/a11y_broken.sh`).
- **Order:** Tab follows the order of reading on all 70 screens, but for the double stops.
- **Not looked at:** photos, a file's page, the note editor, the scanner, Inbox, asks for a code: not on main. English alone. What macOS makes of the tree is for the Mac.
- A secret revealed on purpose is spoken, as in the Swift.
