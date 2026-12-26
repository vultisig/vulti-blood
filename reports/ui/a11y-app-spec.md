# What the Swift app gives a screen reader and the keyboard

For the four screens groups. Read at vultisig/vulti 3f6bfc16, `apple/Shared/UI` unless another folder is named; a number is a line. The Mac only: what is iPhone or
Watch alone is left out. What a test holds against the Blood screens is `blood/ui_app/tests/a11y_spec.blood`; faults and their mending: `reports/ui/a11y-app.md`.

**In one line:** a name for every button that is only a symbol, one text for each composite row, nothing for what only decorates, a hint in five places, and otherwise
what SwiftUI gives by itself. Blood gives nothing by itself, so the first table counts as much as the others.

## What SwiftUI says without being told

| In the Swift | A screen reader hears | In Blood |
|---|---|---|
| `Button`, also one that is `.disabled` | button; "dimmed" when it is off. It stays a button | `v.button_box`; off: `v.text_box`, `v.describe(ui.DISABLED, "")` **and `v.describe_role(.Button)`** |
| `Menu` (RootView 812; VaultViews 134, 564, 573, 583, 829; EmergencyViews 332, 439; NoteEditor 1228), `Picker` in a form (VaultViews 1111, 1350; ItemViews 361; AgentViews 80; ImportViews 213) | pop-up button, with label and value; its items are menu items, the chosen one is marked | `v.describe_role(.PopUpButton)`; items `.MenuItem`, `ui.SELECTABLE \| ui.SELECTED` |
| `Picker` `.segmented` (VaultViews 217, 2455; EmergencyViews 84; HealthViews 223; ItemViews 176; LoginAskViews 35, 116; PhotoViews 152) | radio group of radio buttons, one selected | `v.describe_radio(on)` |
| `Toggle` | in a grouped form a switch, elsewhere (AgentViews 56) a check box; on or off, with its label | `ui.kit.switch_compact`; `ui.kit.checkbox` |
| `Stepper` (VaultViews 1327) | stepper with its label; up and down change it | `v.describe_range(..)`, `v.on_action(ui.ACT_INCREMENT, ..)` |
| `DatePicker` (ItemViews 430) | date field, each part by the arrow keys | no counterpart; the stand-in's buttons must name the part ("Day, less") |
| `DisclosureGroup` (VaultViews 1226; HelpViews 968) | disclosure triangle, open or closed | `v.describe(ui.EXPANDED, "")` when open |
| `NavigationLink` (VaultViews 262, 409, 465, 2542; HealthViews 123, 282, 374, 445) | button with the row's texts as one | `press_row(said)` |
| `Section("...")`, `.navigationTitle` | heading; the page's name is the window's title | `v.describe_heading()` |
| `ProgressView` | progress, "in progress" or its share | `ui.kit.spinner`; give it a name |
| `TextField`, `SecureField`, `TextEditor` | field by its prompt; secure field with no value; text area | `v.text_field`, `v.secret_field`; the notes' stand-in: no role yet |
| `.sheet`, `.alert`, `.confirmationDialog` | the rest of the window is not read; the title first | `v.describe_dialog()`, and its title as a heading |

## Said on purpose

### The way in (group A)

| Swift | Element | Said |
|---|---|---|
| RootView 51 | the line about this device's keys | identifier `identityProblem` |
| RootView 432 | each setup | "{devices}. {line}", then ". Soon" for one that is not there yet |
| RootView 457, Common 68, 201, HelpViews 229, 772, 784 | the setups' pictures, `Badge`, the grid, help pictures, the shield | nothing: decoration |
| RootView 635 | each step of `JoinSteps` | "Step {n} of {total}, {title}", ", {detail}" if any; its parts are not read |
| RootView 806 | Get | "Get", or "Getting" while it runs |
| RootView 824 | + on the locked home | "Add" |
| RootView 832 | help beside Get | not there while Get is in use |
| RootView 939 | the version | "Version {0}" |
| HelpViews 143 | each (?) | "Help: {topic}" |
| Common 107 | a QR code | "Vulti code": never what is in it |
| Common 555, 563 | the eye and the x of the big field | "Show" or "Hide"; "Clear" |
| EmergencyViews 275, 353, 449 | the picture's button; each gallery picture; choose | "Choose another picture"; "{style} picture {n}"; "Choose image" |
| EmergencyViews 782 | a code or picture shown full screen on a tap | also a button; hint "Shows it full screen" |
| Common 235 | "Linked to {device}", "Synced {time}" | read as one |

### What Get finds (group A), asks and sharing (C, D)

| Swift | Element | Said |
|---|---|---|
| RootView 1384, 1494, 1605 | the eye on a card, an item, a login | "Reveal" or "Hide" |
| RootView 1426, 1565, 1662 | copy buttons | "Copy number", "Copy username", "Copy password", ... |
| RootView 1854, 1977 | copy of a code | "Copy"; "Copy code" |
| RootView 2255 | the first letter in a circle | nothing |
| RootView 2106 | "Drop it here" over the window | read as one |
| RootView 2148, 2227 | a file being sent; its steps | "Sending, {0} of {1}" or "Waiting for {0}"; each step's name |
| LoginAskViews 99 | a login to tick | selected when it is |
| InboxViews 33, 161 | the Inbox; a row in it | "Inbox, {0} pending" or "Inbox"; one text |
| UnsyncedViews 80 | a change that waits | one text |

### The list (A) and files (B)

| Swift | Element | Said |
|---|---|---|
| VaultViews 156, 945 | + in the bar and floating | "Add" |
| VaultViews 571, 593, 600 | the bar's menus and gear | "Sort", "Show", "Settings" |
| VaultViews 616 | the link's line at the foot | a button; hint "Shows the code your other device scans to open" |
| VaultViews 276, 285, 2598 | "Syncing ...", "Preparing Get ...", the first fetch | each one text |
| VaultViews 350 | a group's row | "{name}, {count}"; hint "Shows these logins" or "Hides these logins" |
| VaultViews 366 | "Retired" with its count | one text |
| VaultViews 439, 2560, 2563, 703, 715 | signs on a login's row | "Passkey", "2FA code", the decoy's and Retired's word, "Recent" |
| VaultViews 747, 2417, 2451 | a filter pill, a letter's tile, the mode switch | selected when it is on; a tile is "{letter}, {count}" |
| VaultViews 2450, 2456 | the mode switch's two sides | "Passwords", "Files"; the same as tool tip |
| VaultViews 2528, 2549 | the first letter in a circle | nothing |
| VaultViews 196 | the explorer's back | "Back to {folder}", "Back to Files" at the first level |
| VaultViews 811 | a folder | identifier `folder-{path}` |

### A login, an item, a file (A, B)

| Swift | Element | Said |
|---|---|---|
| Common 258, 263; ItemViews 944, 949 | the eye and copy on each row | "Reveal" or "Hide"; "Copy {label}", the label inside the sentence in lower case but in German |
| VaultViews 1190 | the bars of use | "Uses per month, last 12 months: {twelve numbers}" |
| VaultViews 1649, 1690 | copy of the code; the ring | "Copy code"; "{0} seconds left" |
| VaultViews 1320, 1323 | the form's eye and wand | "Reveal" or "Hide"; "Generate password", then "Generate another", with the tool tip "Generate password" |
| VaultViews 1053, 1069 | Retire, Open site | tool tips "Retire: leaves the list, Get and AutoFill; restore it under sort Retired", "Open site" |
| VaultViews 2138 | copy of the SSH lines | "Copy", then "Copied" |
| ItemViews 395 | the eye on a form's field | "Reveal" or "Hide" |
| ItemViews 420, 426 | a date; its x | "Add {label}" when empty, else "{label}, {day}"; "Clear {label}" |
| ItemViews 472, 753; PhotoViews 216, 226, 534, 563 | photos | "Remove photo"; the photo's label or "Photo"; "Take {side}", "Remove {side}", "Previous photo", "Next photo" |
| FileViews 247 | the preview | "Preview of {name}"; hint "Opens it" |
| HelpViews 192, 965 | a help sheet's lines; a picture in the docs | one text; the picture's own words |
| NoteEditor 1244, 1382 | the note's menu; each format button | "More"; "Heading", "Bold", "Italic", ... also as tool tip |
| Extension/QuickViews 129, 216, 219; MacAutoFill 313 | the AutoFill window (stays Swift) | "Recent", "Reveal" or "Hide", "Generate password" |

**Nowhere in the Swift:** a set order of reading, a custom action, a value of its own, or a header trait. Rows are read as they stand.

## The keyboard

| Swift | What |
|---|---|
| RootView 529, 732; EmergencyViews 52, 53, 628, 742; VaultViews 2099 | **the cursor is in the first field when the screen appears** |
| RootView 525, 715, 718; EmergencyViews 95, 97, 725, 728; VaultViews 2075, 2077 | Return goes to the next field, in the last one it does what the button does |
| RootView 786; Extension 70 | Return in the Get field gets |
| EmergencyViews 610; VaultViews 904 | Return in the check's passphrase checks; in a folder's name it is Done |
| Common 543 to 548 | the eye swaps the field and the cursor stays in it |
| `.confirmationAction`: FileViews 45; ImportViews 61, 64, 143; ItemViews 234, 974; VaultViews 914, 1368, 1719, 1981 | Return presses Save, Add or Done |
| `.defaultAction`: AgentViews 91; HelpViews 202; RootView 1701, 1905; BrowserExtensionViews 150; InboxViews 81 | Return presses Allow, Got it, Share, Done |
| `.cancellationAction`: CodeLinkViews 49; FileViews 44; ImportViews 63, 139; ItemViews 227; VaultViews 913, 1367, 1718. `.cancelAction`: AgentViews 94; HelpViews 206; PhotoViews 473; RootView 1708, 1909 | Escape cancels or closes. In the asks it **declines** |
| every `role: .cancel` in an alert or a confirmation | Escape is that button |
| PhotoViews 489 to 492 | left and right turn the photos |
| VultiMacApp 89 | Cmd-? opens Vulti Help. New is taken out of the File menu (53) |
| NoteEditor 1356 to 1365 | Cmd-B, I, K, '; Shift-Cmd-X, L, 7, 8 |
| VaultViews 446, 450, 812, 816 | the context menu of a row: also by VoiceOver's own menu command |
| VaultViews 518 | search. Cmd-F, Cmd-L and Cmd-N are the Blood app's own; the Swift has none |

**Order:** nowhere set, so it is the order of reading: down the screen, and from the leading side in a row. Without the system's "Keyboard navigation" the Mac's Tab goes to
fields alone; Blood's goes to every control.

**Said from knowledge of SwiftUI, not measured:** the first table, and that `.confirmationAction` answers to Return. The Mac agent can read both off the running Swift app with
`mac/ui-probes/a11y/ax.swift` (`ax <pid> tree`).
