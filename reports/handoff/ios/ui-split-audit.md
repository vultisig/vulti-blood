# Where the UI is split by device: the file list

An audit by reading, 2026-12-31, by an agent of Blood iOS, of main as it was that day at about 12:49 local time. Nothing was built or run for it.
"Size now" was counted; **"Could go" is an estimate by reading**, not a promise. Rows 1 and 2 overlap. Look at the file again before you take
lines out: main has moved since.

The aim, in the owner's words: "the whole point of moving to blood was less UI code". Who takes which row stands in the queues, not here.

## Main

Most pages are single, but there are real splits.
- The largest is Android. Its workspace.sh patches the shared screens at build time, adds its own screens, and sets a second switch, `s.handset`. This is invisible when reading blood/ui_app.
- Next are three file viewers, four drawings of the fill form, and a family of phone-only buttons.

Ranked by UI lines that could go ("could go" is my estimate; other counts are measured):

| # | Finding | Size now | Could go | Class | Smallest way to one version |
|---|---|---|---|---|---|
| 1 | Android-only screens and patches: preview.blood 335, item_camera.blood 134, photo.blood 78, file_actions.blood 51, plus 8 patches (file-actions, file-menu, folder-actions, item-camera, photo, preview, scan-paste, sheet-actions; 432) | ~1,030 | 450-600 | Split without good reason; only the Camera2 calls are the system's | Move into blood/ui_app/screens; replace `handset` with host capabilities (shutter, paste); use the desktop's Take Photo sheet (desktop.blood) |
| 2 | Three in-app file viewers: Android preview.blood (text, PDF, image; also counted in 1), Linux/Windows file_text.blood 116, Linux/Windows PDF pager windows/ui_shell/pdf_win.blood 145 + pdf.patch 86 | ~680 | 250-300 (overlaps 1) | Split without good reason. Quick Look on Mac/iPhone is justified | One shared viewer for hosts without a system preview |
| 3 | Fill form drawn four times: mac AutoFill.m ~172, ios/ext/Panel.m 302 (whole file), android sheet.blood:386-537 ~152, d_fill.blood 154 | ~780 | 150 now, ~450 if extensions can host Blood | Mac: justified by its own comment (the toolkit draws only in windows it opened). iPhone: unclear, since BloodView is a UIView; memory limits not checked. Android: split, it already draws with Blood | Android draws from the shared parts (core/fill_panel.blood). d_fill.blood is used only by tests and web-demo |
| 4 | Phone/iOS/Android button copies: look.blood `ios_sheet_action`, `phone_alert`, `alert_action`; entry.blood `ios_sheet_pair`, `form_action`; camera.blood `phone_camera_action`; d_docs.blood:315 `android_help_recovery`; d_help.blood `help_done`; rows.blood `phone_plain_*`; files.blood `file_link_action`; folders.blood `ios_move_row`; Android `phone_sheet_button`, `phone_sheet_pair`, `phone_file_action` | ~200 | 120-150 | Split without good reason; they differ in height, font scale and wrapping | One `look.button` with touch height, text scale and wrap from state |
| 5 | Second layouts by OS: way_in.blood `check_ways`, `key_open_actions`, `upload_word`, `phone_scan_controls` (81); d_help.blood `draw_error` (45, two bodies); pictures.blood `phone_gallery_title` + else branch (~30); rows.blood `phone_detail_end` (19); items.blood `phone_date_row`/`phone_date_turn` (49) | ~225 | 80-110 | Split without good reason | Keep the wrapping version for all; choose by room and touch size, not OS |
| 6 | iPhone scanner controls drawn twice: main.m:22-78 in UIKit and entry.blood `paint_scanner` (~35), beside the shared camera page | ~90 | 35-55 | Layer above Metal: justified. Duplicate buttons: unclear | Put Blood's controls above the camera layer, or keep one set |
| 7 | "Save image" to the gallery beside "Save to Files" is Android only (way_in.blood:36-60, 715) | ~25 | 0-20 | Unclear; iOS has a photo-save job (`.ToPhotos`) | Ask the host whether it has a gallery |
| 8 | Share/save step logic written twice: ios/ext/sheet.blood 332, android sheet.blood:1-340 | ~670, mostly logic | not estimated | Unclear; I compared outlines, not line by line | Move the common steps beside core/fill.blood |

**Watches are outside the shared UI.** The Apple Watch app is the released SwiftUI over the Blood core (watch/drop-in.sh). Wear OS is the released Kotlin (wear/release.sh). Both sources are in another repo, so I could not count them. A shared Blood view exists (watch/view, 193 lines) but I found it used only by previews and web-demo.

**OS checks in blood/ui_app/screens (origin/main, occurrences):** list 52, entry 45, way_in 31, d_rowmenu 21, d_docs 16, d_browsers 16, files 14, d_help 13, folders 10, fields 10, camera 10, d_note 9; every other file 6 or fewer.
- **Metrics:** list, fields, pills, look and pill_layout are mostly sizes, touch targets and colours on one page. `iphone_list` restyles the list; it is not a second list.
- **Real system differences:** native menus and alerts on Mac (`s.real`), SSH agent, Safari, polkit/Hello, reminders permission.
- on_mac/ (537 lines) is host code, apart from the "Vault unavailable" window in real_app.blood.
- Android's Java has no Vulti pages; Fill.java's RemoteViews rows are required by Autofill.

**Not looked at or not verified:**
- android/ui_shell/paste.blood (206 lines, a Paste popover; may be a toolkit gap)
- mac/swift, taken from file names as bindings for the Swift app, not UI
- mac/ui-probes, web-demo pages, the browser extension's own UI, installers
- d_note, d_ssh, d_work, d_watch and backup beyond their OS checks
- how any page looks on a device

## The first-run page (`vulti-wip/ios-first-run` 6473dcea1, not on main)

One page for every app. Already mended there: rows come from the host (`Now.Permits`), the page starts from `App.load`, "off" opens the app's
own settings page by an ask of its own (`Now.AppSettings`), and its Continue button is the setup page's (`continue_button` in way_in.blood).
Still open:
- Mac, Android, Linux and Windows answer "" to `Now.Permits`, so they show the welcome alone. Each needs its row names and an answer to `Job.Allow`.
- There is a row for Safari's extension only. Chrome, Edge and Firefox need one shared row that opens the steps of d_browsers.blood `draw_steps`.
- The Mac opens the road at launch (on_mac/real_app.blood:53-59). It has to wait for `wants_network` first, or the system asks before the page does.
- Two introductions in a row: the welcome, then "How Vulti works" opens by itself (d_help.blood `help_once`). Keeping one is the owner's to say.
