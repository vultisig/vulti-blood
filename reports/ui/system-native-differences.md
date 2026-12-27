# What macOS draws in the Swift app, and what stands in its place in ours

2026-12-27, system session, by reading only. The Swift side: the 316 pictures and frames of `reports/handoff/mac/ui/reference/`, measured in points, and vultisig/vulti 3f6bfc16.
Ours: vulti-blood main and the toolkit, read as code. **I had no picture of our app on a Mac**, so our numbers are what the code asks for. Not pictured on the Swift side either, and marked so
below: open menus, the system's panels, the shadow and the dimming round a sheet or an alert.

## The five that matter most

1. **The window is opened without a toolbar.** `main.blood` leaves `toolbar` out, which is `.None`. The Swift's window has one: a bar of 52, the three window buttons centred at 26, 49 and 72 from
   the left and 26 from the top, and corners of about 26. Without one macOS gives a title bar of its own, lower size and with other corners and button places. `toolbar: .Unified {}` in the window's
   kind is there for this and costs one line; whether it then matches is for the Mac.
2. **Alerts are drawn as small sheets.** Every question ("Delete …?", "Export every password …?", "Error") is macOS's own alert in the Swift.
3. **The menus of +, Sort, Show, the pickers and the note are drawn by the app** (`draw_menu`, marked STAND-IN). In the Swift they are the system's. `sh.popup_menu` does them.
4. **Sheets are panels inside the window,** in another size, with other corners and without the two bars.
5. **The caret and the selection in a field** have other colours, and the caret another width.

## Window and bar

| | Swift | Ours | To match |
|---|---|---|---|
| Bar | 52, a real toolbar | 52, drawn, over a title bar without a toolbar | `toolbar: .Unified {}` |
| Window's corners | about 26, macOS's continuous curve | macOS's for a window without a toolbar: not known to be the same | the same line |
| Window buttons, centres | x 26, 49, 72; y 26 | macOS's for no toolbar | the same line |
| Lock | x 96 to 166, y 8 to 44 | begins at 84, y about 12 to 48: the row is 52 high with 8 above and nothing below | left 96; as much below as above |
| Title | "Vulti" after Lock, at 178; bold | 15, semibold, 10 after Lock | 12 after Lock |
| Tools | 172 wide, x 401 to 573 | as wide as its signs | by picture |
| Search | 301 wide, ends 8 from the right edge | the same width, ends 10 from the edge | right 8 |
| Shadow under the bar's pills | soft, reaches some 25 below them | none | `shadow_blur` on the three pills |
| List under the bar | goes on under it and fades out | stops at the bar | the app's; the most visible of these after the corners |
| Narrow window | Sort, Show, Inbox and Settings go under "more", Search becomes a button | smaller gaps, Lock without its word, Search on a line of its own | a choice for the owner: ours shows more |
| Dragging the window by the bar, double click on it | macOS's | not known: Blood draws there | to try on the Mac, with and without the toolbar |
| Full screen | the bar stays with the window | the toolkit hides an empty toolbar | to look at |

## Sheets

| | Swift | Ours |
|---|---|---|
| What it is | a window of macOS's own on the main window; the main window can still be moved | a box drawn in the main window |
| Size | 470 wide always; 612, 492, 480 or 245 high and so on, the same at every window size (`reference-mac.md`); Help 400 x 560 | 460, 420, 400 or 380 wide, as high as what is in it, never more than the window |
| Corners | about 26 | 12, with a line of 1 round it |
| Bar at the top | 47.5 high; #FFFDFD light, #202324 dark; the title at the left, 48 in, bold; a soft line under it. Empty for a login | none; the title is centred in the body, 17 or so |
| Bar at the bottom | 60 high, a line of 1 above it; #FFFFFF light, #25282A dark | none; the buttons follow the body |
| Buttons | both at the right, 20 from the edge, 8 apart, 24 high: Cancel on a pale ground, the other filled with the gold; corners about 6 | Cancel at the left edge, the other at the right, both words alone, 26 high |
| Scrolling | the body between the bars | the rows, up to the window's height |
| Dimming and shadow | macOS's; **not in the pictures** | black at 35 %, no shadow |

A toolkit sheet that is a real window is possible, and large: it needs a second drawing window tied to the first. I would first draw it alike: size, corners, the two bars, the buttons. What cannot be
had that way: a sheet higher than the window (612 in a window of 600), which macOS lets stand out below.

## Alerts

| | Swift | Ours |
|---|---|---|
| Size | 260 wide; 96 high with a title alone, 186 and 194 with a text | 380 or 420 (questions), 280 (Error), as high as needed |
| Corners | about 26 | 12 |
| Title | 13 bold; centred when it stands alone, at the left (21 in, 19 down) with a text under it | centred, larger |
| Text | 13, at the left | 12, centred |
| Buttons | two of 112 x 30, capsules, 6 apart, 15 from the edges, Cancel at the left; one that deletes has red letters on a red ground | words alone |
| The field in "Delete vault" | 204 x 24, white, with macOS's blue ring | the app's own field |
| Ground | see-through glass over the app; the pictures show it alone, so its grey is not what a person sees | the page's colour |

**In the toolkit now:** `ui.Alert` with a title, a text, up to four buttons with their roles and an optional field. `sh.alert(..)` shows macOS's own `NSAlert` as a sheet on the window;
`v.alert(..)`, given the same value, draws a stand-in of the measures above where there is none (Linux, scenes without a window) and nothing on a Mac. The answer is a message, what is typed a
`SystemEvent.AlertText`. The field is for "Type DELETE" and "Your own label", never for a secret: AppKit keeps its text where nobody overwrites it. Not run on a Mac yet.

## Menus

| | Swift | Ours | To match |
|---|---|---|---|
| Menu bar | the system's | the system's, words read off a Mac | done |
| Right click on a row | the system's | `sh.popup_menu` | done |
| +, Sort, Show, note, upload, files | the system's, opens at its button | drawn: 240 wide, corners 10, rows 28, no ticks but a colour, no separators, no "2FA by kind" beneath Show as a menu of its own | `sh.popup_menu` with `checked`, `submenu`, `separator` and `symbol` |
| Pickers (Label, Method, Type) | a pop-up button: opens with the chosen item over the button | the same drawn menu, at the window's right edge | `sh.popup_menu`, with `at_point: true` on the chosen item, which macOS then lays over the point |
| Keys in an open menu, typing to find | macOS's | Esc alone | comes with it |

No open menu was pictured, so this is from the code.

## Panels

Open and save go by the system's panels (`ui_shell/panel.blood`), as a sheet on the window, and sharing, Quick Look and Photos by `ui_shell/show.blood`. By reading they are the same panels.
Two differences: `.Codes` asks for any file where the Swift names four types (json, plain text, text, data; "data" lets nearly everything through, so little changes); and the share menu opened at the
window's left edge in the Mac's test, not at its button (`screens-mac-2.md`).

## In a field

| | Swift | Ours |
|---|---|---|
| Caret | 2 wide, 15 high at 13 points; the app's gold (#775A29 light, #E2C18F dark) | 1.5 wide, as high as the line; black or white by the ground, except in the note, which has the gold |
| Selected text | #D6CDBE light, #82786A dark: the gold, pale | blue at 32 % for plain and secret fields |
| Caret beside a selection | none | none since this commit |
| Ring round a field | none in a form; blue in an alert | the toolkit's own |

The colour of the caret is the app's to say (`caret_ink` in the field's style); a field's selection takes `selection_ink`. The width is the toolkit's. With the last step the
system's caret takes ours over after half a second, so a different width would show as a jump: once the Mac has shown its width I set ours to it.

## Smaller parts that macOS draws

| | Swift | Ours |
|---|---|---|
| Scroll bar | overlay, a knob of 6, shown while scrolling | none found in the toolkit's scroll boxes |
| Switch | 36 x 16, the knob a flat pill, gold when on | the app's own drawing; compare by picture |
| Pop-up button | the word, then a grey disc of 20 with two arrows | the word alone, in gold |

## Not told by the pictures

Dimming and shadow round sheets and alerts; how a sheet comes and goes; any open menu; the panels; how the bar looks while the window is not in front. A picture of the whole screen, with the test
vault, for one sheet, one alert and the + menu would settle all but the last two.
