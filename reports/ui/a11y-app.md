# The app's screens for a screen reader and the keyboard: what is wrong, and how to mend it

For the groups A to D. What the Swift app gives: `reports/ui/a11y-app-spec.md`. The toolkit's calls: `reports/ui/a11y.md`.

**6 faults on 75 screens** (99 at b81318eb): A 5, D 1. All are parts of the app that are not there yet, but D's pop-up "For".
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
| done | the list by keys: up, down, page up and down, Home, End; the row is scrolled into sight and Return opens it. **Not compared with the Swift:** its list is a plain `List` (VaultViews 492) with no key of its own in the source, so what macOS does there is for the Mac agent to say | `App.row_after`, `show_line` in `list.blood` |
| A | not there yet: help (?), the version, + on the locked home, Inbox, Import Codes and How to import in the menu, Open site, the bars of use, another picture | in the table |
| B | the icons Rename, Delete, Move to beside a row do not say of what; stand-ins for the context menu: `v.on_action(ui.ACT_SHOW_MENU, ..)` | VaultViews 450, 816 |
| D | the agent's three times are buttons with "✓" in the name: `v.describe_radio(on)` | AgentViews 80 |

## What the check does, and what it cannot

- Seven kinds: no name; no role; read twice; never reached by Tab; Tab out of order; a secret's text or a run of dots that is not one of the Swift's fixed ones; the start, Return and Escape. And 90 lines
  of the Swift's.
- 29 wrong copies of the screens, each caught (`tests/a11y_broken.sh`).
- **Order:** Tab follows the order of reading on all screens.
- **Not looked at:** photos, a file's page, the note editor, the scanner, Inbox, asks for a code: not on main. English alone. What macOS makes of the tree is for the Mac.
- A secret revealed on purpose is spoken, as in the Swift.
