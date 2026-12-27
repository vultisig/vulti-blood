# The Blood app beside the Swift app, screen by screen

2026-12-27, Mac. vulti-blood `e4f694c2`, toolkit `a350b25c`; the pictures of `reference/` (Swift test build, amber palette). 76 of the 79 states were compared, each light and dark, at 900 x 652 and
460 x 652 (632 for the locked screens): 304 pairs. 56 input states (rest, pointer over, pressed, typed, menus and so on) were pictured on both apps, light and dark; the ones below are measured. Points; x and y from the window's (or the sheet's) upper left corner. "Swift → Blood" throughout.

**Read first**

- **Palette.** The references and Blood are amber (#7D581D). The newest Swift source (`848ffe78`, Common.swift:286–303) is red (#B3122A light, #FF4A55 dark; error #8B1D8F, decoy #4A5F8C).
  Every colour here is against the amber pictures. If red is wanted, `ink()` in look.blood:15 changes as a whole.
- **Main has moved on** (`cde53782`) since the build. From its diff, not run: `check-key` now has Scan beside Choose image, and the camera pages changed. All else below should still hold.
- My copy differs from main in its name, Bonjour type and network (off), `screen_share_private: false` so that it can be pictured, and no "software key" line. The window title "Vulti" and version "26.6 (1)" come from my bundle: not differences.
- Swift lines are in `apple/Shared/UI`, Blood lines in `blood/ui_app/screens`.
- "Known" = already in `reports/ui/visual-differences.md` (#) or `system-native-differences.md` (SN).

## The 15 worst

| # | State | Element | Swift | Blood | Where |
|---|---|---|---|---|---|
| 1 | home, once a letter is typed | Get field and button | stay in the middle: box y 312–372, x 210–542 | jump to the top: y 72–132, x 212–582 (−240) | RootView:783 / way_in.blood:28 |
| 2 | home, rename, emergency forms | field with the focus | 2 pt ring #7C591E | no ring: 1 pt #BEB09F as at rest | Common:523–577 / way_in.blood:65 |
| 3 | home | signs in the field | magnifier at x 229, words at x 256, clear button at x 507 | none of the two; words at x 230 | Common:523–577 / way_in.blood:66 |
| 4 | every field | placeholder | grey #7B736B | full text colour #393124: looks filled in; in secret fields also monospaced ("Vault name" 74 → 91 wide) | way_in.blood:65 |
| 5 | every disabled filled button | Get, Save, Create vault, Open | ground #CBB8A0 (Save #C8B7A0), words readable | #D7CCC3 (#D7D0C9), words can hardly be seen | Common:449 / look.blood:119, 127 |
| 6 | open-with-key, check-key, picture-gallery | Choose your key, Choose image, Upload a picture | a quiet word with a picture sign (and a chevron) | filled brown button, 240 x 56 | RootView:237, EmergencyViews:336 / key_pictures.blood |
| 7 | home, home-no-vault | Unlock, Scan, Add vault | lock, QR and + signs; semibold; middle y 546 (Add vault 540) | no signs; medium; 526 (Add vault 568, Scan +20) | RootView / way_in.blood:47–54 |
| 8 | home | mark and name | shield with a keyhole, VULTI 86.5 wide (tracking 4), y 156 | SF shield with a padlock, 70 wide, y 128 | HelpViews:785 / way_in.blood:33–34 (`Sketch.shield` has the right mark) |
| 9 | list, all pages | icons | Inbox 28.5 x 20.5, copy 13 x 16, eye 17.5 x 11, dark and firm | 11.5 x 9, 11 x 15, 15 x 9.5; thin and pale (#7C591F → #886A46) | look.blood:69, 172 |
| 10 | list | backup notice | box #F7F1EE, 64 high, two buttons on grounds 24 high | peach #F5E5D6, 78 high, bare words; all below +12.5 | EmergencyViews:884 / backup.blood:155–169 |
| 11 | list, list-decoy | passkey sign, tags | at the right end (763); "retired 17 Nov 2026" and "decoy" in capsules | in the middle of the row (432); no retired tag, decoy bare in brown | VaultViews:408, 694 / list.blood:355 |
| 12 | site-accounts | page | head with a disc "H", "2 accounts", Recent, All, rows with disc and dates | two plain rows, 488 wide, that name the site and not the account | VaultViews:468, 2531 |
| 13 | health | "Let an agent change them" | choice of agent, steps, prompt, Copy prompt | not there | HealthViews:238 / health.blood |
| 14 | unlocked + menu | items | Secret key, icons, a separator | no Secret key: not to be made from an open vault | VaultViews:135–157 / list.blood:379 |
| 15 | login, items | rows | "Added 7 Dec 2026 · Last used today 06:34"; Notes box 52 high; date row 30 high | "Added 7 Dec 2026"; Notes 32 and date 14 high, the words run out of the box | VaultViews:1131, 2576, ItemViews |

Three single causes in Blood mend much: `off_ground` (look.blood:127) lays 0.4 over the ground and again over the word, whose style has the ground too (#5); `symbol` (:69) asks for weight 0 and
14 pt (#9); `button` (:110) can carry no sign (#7, #6).

## Text fields

- **Get field at rest.** Box x 210–542 → 212–544, y 320.5–380.5 → 354–414 (+33.5). Its 1 pt line falls on half pixels and is blurred. Get x 552 → 556. The "?" beside it x 666.5 → 669.
- **Get field, found and none.** Middle y 80 → 90 with a result; `home-none` stays in mid-page in Swift (y 288 words "None found") and is at the top in Blood (−186). The found card: a peach card,
  500 wide, small captions over the values, against plain rows with the name at the left and the value at the right (RootView:1244).
- **Caret.** 16 high in Swift everywhere; 24 in Blood's Get field, 26 in sheets. Colour alike (#7C591E) but in Search: #007AFF → #7C591E.
- **First focus.** Swift puts the caret in the first field of New Folder, login, code, card, ID, Wi-Fi, rename, emergency forms, and selects what is in it (Rename Folder, Edit). Blood focuses none (only add-vault-name and rename-vault have it).
- **Form values.** Right edge 440 → 431.5; in item forms 440 → 430. Password dots 386 → 358.5. Eye x 396.5 → 382.5, wand 425 → 420, so 11 → 22.5 points between them.
- **Shown password in a form.** SF 13 → monospaced. (On a login's page: known #1.)
- **Secret fields in capsules.** Words x 292.5 → 306; eye 20 x 12.5 → 15 x 9.5. In card-new, Number, CVV, PIN: monospaced placeholders, "Security code" 82.5 → 103 wide.
- **Setup key.** Plain text and no eye in Swift; dots and an eye in Blood. The error "That isn't a valid setup key." stands inside the box under a rule (box 34 → 73 high); in Blood under the box, x 30 → 20.
- **Missing placeholders:** "Issuer or country" (id-new), "Password" (wifi-new).
- **secret-new, ssh-new.** Swift: small grey label over a monospaced field ("Optional", "The private key, seed phrase or API key", "-----BEGIN OPENSSH PRIVATE KEY-----"). Blood: label at 13 pt, value at the right,
  the placeholder repeats the label. "New key on this Mac" with its text is missing in ssh-new (seen from the locked home, the only way to the form). Save is on in Swift for an empty secret, off in Blood.
- **Search.** 38 → 36 high, y 7 → 8. Magnifier missing, words x 624 → 606.5, clear button (13 x 13 at 867, 20) missing. Focus: 3.5 pt #9BD5FF → 1.5 pt #7E7A79.
- **"This name can't be recovered"** (RootView:499): warning sign and centred, x 354 → no sign, at the left, x 250.5, y −10.5 (way_in.blood:314).
- **Delete vault.** The field has the caret and macOS's blue ring; Blood neither (SN).

## Buttons and their placement

- **Bare words that have a ground in Swift** (24 high, corner 6, #F1EAE3): Back up, Not now, Scan QR code, Enter setup key. Back up's ground is x 104–177, Not now's 193–267.5; Blood's words are x −2 and −9.5, y +6.
  Scan QR code sits on a ground x 30–166, sign at 44 → sign at 32.5 in a plain row (entry.blood:310).
- **Retire, Delete** (login): in a box row 704 x 36 → loose on the page. Item pages have the box.
- **Restore** (login-retired): at the right end of the "Retired …" row → on a line of its own, at the left.
- **Sheets' bar buttons:** y +2 to +2.5. Extra "Done" in Sharing, Logins, Activity, Backup. Back there: brown disc of 30 → a bare chevron. Extra "?" in Sharing.
- **Toolbar.** Edit x 860.5 → 852.5, Open site 816.5 → 813, Inbox 492.5 → 510; the light grounds under Edit and Open site are missing. On the home, Inbox y 60 → 28 (middle), 39 x 26 → 19 x 14.
- **Round + button:** its plus 14 → 17.5 and thinner; no shadow; middle x 845 → 843 (list).
- **Add device** in the foot bar: 11 pt, 53 wide → 13 pt, 68 wide (EmergencyViews:761–764).
- **Missing:** Help: Unlocking on home-no-vault; Copy prompt; Scan on check-key (mended on main by its diff); "Filling in browsers" help in Settings.
- **Update, Keep both, Discard** (pending): 24 → 26 high; the card #F7F1EE → peach, x +6.
- **Extra on the Files pages:** the backup notice, and Sort and Show in the toolbar.

## Icons

| Icon | Swift | Blood |
|---|---|---|
| Copy | 13 x 16, #7C591F | 11 x 15, #886A46 |
| Eye, in rows / in capsules | 17.5 x 11 / 20 x 12.5 | 15 x 9.5 both |
| Chevron of a row | 5.5 x 9, x 786, #B7B3B0 | 5 x 7.5, x 783, #6A5D50 |
| Chevron back | 8.5 x 14.5 | 7 x 12.5 |
| Inbox, list / home | 28.5 x 20.5 / 39 x 26 | 11.5 x 9 / 19 x 14 |
| Kinds of item, in rows | 15 to 16 wide, x 111 | 13.5 wide, x 110 |
| Key / folder in the switch | 8.5 x 16 / 14.5 x 12, white and #222221 | 7.5 x 13 / 12.5 x 9, unselected #695C4F |
| Laptop, phone (add-vault-setup) | 34 x 19 for the laptop, dark | 22 x 12.5, pale |
| Enter setup key | `key` | a keyboard |
| Ring beside a one-time code | 33 wide; the code grey #7D7977, monospaced | 29 wide; the code dark #393125, proportional |

Missing: letter discs (site-accounts), the sign beside "Passkey", the clock beside a recent login in search and site-accounts, the (i) at Version, the up-and-down disc of a pop-up (SN).

## Rows and spacing

- **List:** first box y 65 → 74 (scroll at rest); every row after the notice +12.5 to +13.5. Rows of entries 51 → 52. Foot bar 25.5 → 34 high (top 626.5 → 618), its words y −3.
- **Lines between rows:** #EBE6E3 → #DDD4CB in many forms, darker; and missing altogether between No one-time code and Change password on site, in Settings between the AutoFill rows, and in About.
- **Login page:** Use box 136 → 114 high, so all below −25 to −41. The line after the chart touches the bars.
- **Item pages:** date row 30 → 14 high. **Sharing:** "No other account…" 30 → 14, "Not shared with anyone yet" fits.
- **login-new:** Username row 40 → 36, so everything from Password down −3.5, from Label −15.5, from One-time code −17.5, Other two-factor −34.5.
- **Settings, About:** the words Docs, Privacy, Terms stand some 7 points above their signs. Delete vault is loose on the page. Subtitles wrap earlier (Safari extension: one line → two), so rows are higher.
- **Extra row "Password health"** on list-shared, list-decoy, list-empty; its count (5) is missing on the list.
- **Search results:** Swift keeps the headings Recent and All; Blood shows one bare row. "None found" is extra in Blood in search-none and list-shared.
- **"1 saved login to review":** in a box → bare, x −5.5.
- **Extra rows from the vault's words:** card "Network: Visa"; login-health-old "Unchanged for over a year".
- **Home:** VULTI y −28, line under it −30.5, Needs your key −13.5, version −17; no title "Vulti Blood" in a 32 high strip, so the window buttons are at y 26 and not 16, x 18 and not 8 (SN asks for a toolbar; the Swift's locked windows have a plain title bar).
- **Lattice:** 1 pt #F7EEE6 → 0.5 pt #F9F0EB in the light; in the dark Blood's lines are the brighter.

## Type

- VULTI: tracking 4 → 0. Line under it 12 → 13 pt (261 → 280.5 wide).
- Unlock, Scan: semibold → medium. Sheet titles about 1 pt larger (Settings 53.5 → 58.5 wide), y −1.5 to −2.
- Badges, "Linked" and "Add / Waits, safe / Next unlock" in the help pictures: **the words are not drawn** in Blood (help; d_pictures.blood:104, 129), light and dark.

## Colours

| What | Swift | Blood |
|---|---|---|
| Words in forms and rows | #262524 (dark: near white) | #3A3225 |
| Second words, values | #7D7977 | #695C4F |
| Titles of sheets | #4E4B4A | #393124 |
| Selected segment | #79551D, words #FEFEFE | #7C591E, words #FEF7F1 |
| Unselected segments | ground #E4DFDC, words #242323, a divider; 69.5 / 68.5 / 68.5 wide | ground #FFFDFB, words #695C4F, none; 71.7 / 63.7 / 59.1 (in forms the ground is peach) |
| Value of a pop-up | #262524 | #7C591E in forms, #695C4F on the login page |
| Decoy tag | #B3404A on a pink capsule | #9A5B03, bare |
| Note's page | #FFF8F5, dark #120D08 | grey #E4E4E7, dark #27272A |
| Dimming under a sheet | #CCCAC8, dark #151413 (Swift test build) | #D3CDCA, dark #0D0805 |
| Rows of Recommended setup | ground at 16 % of the primary | paler |

The Swift's forms use the system's black and grey, not the palette: that is why Blood, which uses the palette, is browner.

## Sheets and alerts

- login-edit-locked 356 → 612 high, login-new-locked 332 → 612. Swift's are as high as what is in them.
- Bar at the top 47.5 with a line; the bar at the foot 65 → 61, its line #E6E6E6.
- Alerts are lower: 96 → 89.3, 138 → 129.9, 186 → 175.9, 194 → 179.2. Width 260 and places of the words alike. The grey ground of Swift alerts and menus in the pictures is glass pictured alone, not a colour to copy.
- Delete in an alert: macOS's bright red → the palette's darker red on pale pink (SN).

## Input states

| Input | Swift | Blood |
|---|---|---|
| Pointer over a row, a filled button, Back up | nothing changes | row #F0E9E4; button #87652E; Back up gets a capsule #EBDECC |
| Row pressed | #F0EAE7 | #EAE1DC |
| Filled or word button pressed | shrinks to 0.95 and dims (Common:406) | colour alone, #927240 |
| Copy pressed | the icon dims and shrinks | a grey ground behind it |
| Segment pressed | #BAB5B3 | #E2DCD8 |
| Switch | track 36 x 15, off #DED8D6, a soft shadow at the knob | same size and place, off #D3CDC8, no shadow |
| + menu, open vault | Login, Card, ID, Wi-Fi, Secret key, line, Import… | no Secret key, no signs, no line |
| Sort, Show | heading, tick; no "Files (0)" | none; "Files (0)" extra |
| Label menu | also the vault's own labels and "Your own…" (VaultViews:1099–1117) | neither: no own label can be given |

Menus opening at the window's edge and their drawing: known (SN). Motion: known #20.

## All 79 states

Pixel % counts any pixel that differs, so a moved page counts high; read it with the last two columns. "Differences" counts measured properties, not things to mend: one shift makes many. "Worst move" can be a piece of a text that wraps otherwise, or a button that became wide. On the three alerts the % is
high because of the glass ground named above, and on the note because of the page's grey.

| State | In the Blood app | 900 light % | 900 dark % | 460 light % | 460 dark % | Differences, 900 light | Worst move in points, 900 light |
|---|---|---|---|---|---|---|---|
| activity | yes | 2.96 | 23.59 | 5.03 | 23.64 | 24 | 14.5: text "Activity", ink right edge |
| add-vault-name | yes | 11.10 | 11.28 | 17.74 | 17.94 | 41 | 126: text "This name can't be recovered", ink right edge |
| add-vault-setup | yes | 8.84 | 8.84 | 17.87 | 17.87 | 42 | 21: button "This computer, a picture key and a Q, ink y |
| backup-export | yes | 9.66 | 33.10 | 13.08 | 34.29 | 48 | 353: text "For when the code or key is lost. Both, ink x |
| card | yes | 3.26 | 3.32 | 5.86 | 5.97 | 113 | 64.5: text "Test Bank Visa •• 1111", ink y |
| card-new | yes | 6.62 | 25.23 | 9.13 | 26.39 | 109 | 36: field "CVV", ink x |
| check-key | yes | 8.23 | 8.46 | 11.93 | 12.24 | 13 | 184: button "Choose image", ink x |
| code-setup-key | yes | 5.89 | 43.06 | 8.75 | 43.37 | 23 | 10.5: text "One-time code", ink right edge |
| delete-folder-ask | yes | 99.58 | 99.61 | 99.59 | 99.61 | 31 | 33.5: button "Cancel", ink right edge |
| delete-vault-ask | yes | 92.00 | 93.62 | 92.00 | 93.71 | 42 | 33.5: button "Cancel", ink right edge |
| emergency-form | yes | 12.57 | 12.63 | 25.40 | 25.52 | 43 | 26: field "Passphrase", ink right edge |
| export-csv-ask | yes | 99.32 | 98.51 | 99.32 | 98.51 | 51 | 33.5: button "Cancel", ink right edge |
| file | yes | 1.50 | 1.68 | 2.65 | 3.01 | 46 | 65: text "Contract", ink y |
| file-edit | yes | 10.46 | 31.52 | 13.51 | 32.25 | 30 | 51.5: field "Label", ink y |
| file-new | yes | 10.41 | 31.46 | 13.44 | 32.19 | 31 | 51: field "Label", ink y |
| files | yes | 12.25 | 16.77 | 21.06 | 27.39 | 109 | 577: button "Shopping list, Secure note", ink right edge |
| files-folder | yes | 11.92 | 16.44 | 20.81 | 27.18 | 94 | 592.5: button "Contract, PDF · 48 KB", ink right edge |
| files-folder-empty | yes | 11.62 | 16.26 | 20.38 | 26.90 | 82 | 245.5: field "Search", ink right edge |
| health | yes | 22.73 | 22.84 | 23.00 | 23.23 | 54 | 19.5: text "Reused and weak passwords", ink y |
| health-reused | yes | 1.88 | 1.94 | 3.45 | 3.57 | 49 | 41.3: button "willownews.example, ada.reader", accessibility frame, middle y |
| health-scrolled | yes | 28.87 | 22.63 | 50.78 | 33.51 | 47 | 214.5: text "Click Reused or Weak to see those logi, ink y |
| health-weak | yes | 2.14 | 2.26 | 3.60 | 3.86 | 36 | 12: button "cedarclub.example, ada · Weak. If th, accessibility frame, middle y |
| help | yes | 5.58 | 5.40 | 5.58 | 5.40 | 16 | 155.5: text "Changes sync with your other device wh, ink y |
| home-found | yes | 20.92 | 21.05 | 32.27 | 32.39 | 74 | 315.5: text "••••••••••", ink x |
| home-locked | yes | 14.45 | 16.83 | 18.68 | 20.85 | 86 | 180.5: field "Site, App or File", ink right edge |
| home-no-vault | yes | 10.46 | 12.98 | 13.91 | 16.30 | 45 | 30.8: button "Help: How Vulti works", accessibility frame, middle y |
| home-none | yes | 15.85 | 16.02 | 22.62 | 22.82 | 25 | 203.5: field "Site, App or File", ink y |
| id | yes | 1.82 | 2.06 | 3.36 | 3.85 | 68 | 65: text "Ada Passport", ink y |
| id-new | yes | 6.07 | 24.83 | 8.59 | 25.99 | 72 | 2.5: button "Cancel", ink y |
| import-codes | yes | 4.87 | 23.74 | 7.11 | 24.15 | 28 | 8.5: text "Import codes", ink right edge |
| import-passwords | no | | | | | | |
| keep-backup | no | | | | | | |
| list | yes | 16.89 | 18.32 | 27.77 | 31.91 | 204 | 245.5: field "Search", ink right edge |
| list-by-changed | yes | 15.45 | 18.43 | 26.12 | 32.33 | 192 | 245.5: field "Search", ink right edge |
| list-by-label | yes | 13.95 | 17.94 | 26.90 | 31.62 | 174 | 245.5: field "Search", ink right edge |
| list-decoy | yes | 13.74 | 17.87 | 25.14 | 30.57 | 158 | 34: button "hazelclosed.example, ada, retired 17, accessibility frame, middle y |
| list-empty | yes | 2.92 | 7.37 | 7.78 | 15.29 | 113 | 245.5: field "Search", ink right edge |
| list-pending | yes | 15.58 | 18.30 | 27.86 | 31.60 | 195 | 245.5: field "Search", ink right edge |
| list-scrolled | yes | 4.44 | 7.64 | 10.84 | 14.32 | 109 | 245.5: field "Search", ink right edge |
| list-search | yes | 12.78 | 16.80 | 24.05 | 29.84 | 129 | 28.5: text "No backup yet. Your keys don't hold yo, ink x |
| list-search-none | yes | 12.48 | 16.48 | 23.52 | 29.27 | 126 | 28.5: text "No backup yet. Your keys don't hold yo, ink x |
| list-shared | yes | 13.55 | 17.46 | 25.26 | 31.15 | 158 | 28.5: text "No backup yet. Your keys don't hold yo, ink x |
| login | yes | 3.98 | 4.31 | 6.84 | 7.49 | 103 | 35.5: popup "Personal", ink x |
| login-code | yes | 4.09 | 4.19 | 7.20 | 7.43 | 96 | 35.5: popup "No label", ink x |
| login-delete-ask | yes | 99.58 | 99.21 | 99.56 | 99.19 | 33 | 33.5: button "Cancel", ink right edge |
| login-edit | yes | 8.84 | 25.17 | 11.88 | 26.53 | 79 | 36.3: button "Enter setup key", accessibility frame, middle y |
| login-edit-locked | yes | 22.23 | 35.70 | 24.44 | 36.84 | 42 | 27.5: field "Password", ink right edge |
| login-edit-scrolled | yes | 9.43 | 26.01 | 12.49 | 27.13 | 104 | 192.5: field "Notes", ink x |
| login-health-old | yes | 4.42 | 4.79 | 7.35 | 8.09 | 96 | 56: text "Added 14 Aug 2025 · Last used today 06, ink right edge |
| login-health-reused | yes | 4.51 | 4.57 | 7.86 | 8.00 | 90 | 35.5: popup "Shopping", ink x |
| login-health-weak | yes | 5.09 | 5.13 | 8.73 | 9.00 | 91 | 35.5: popup "No label", ink x |
| login-new | yes | 8.46 | 24.07 | 10.62 | 25.25 | 76 | 34.9: popup "None", accessibility frame, middle y |
| login-new-locked | yes | 22.40 | 36.89 | 24.38 | 37.84 | 26 | 16.5: button "Reveal", ink right edge |
| login-new-scrolled | yes | 8.42 | 24.66 | 11.24 | 25.71 | 91 | 40.5: text "Username", ink y |
| login-passkey | yes | 4.07 | 4.01 | 7.01 | 6.89 | 76 | 647: button "Delete", ink right edge |
| login-retired | yes | 4.21 | 4.45 | 7.32 | 7.79 | 99 | 647: button "Delete", ink right edge |
| login-reused-with | yes | 1.60 | 1.66 | 2.94 | 3.08 | 38 | 20.5: text "Same password as this login. Change it, ink y |
| login-scrolled | yes | 6.27 | 5.21 | 11.36 | 8.92 | 99 | 76: button "Change password on site", ink y |
| new-folder | yes | 58.47 | 99.98 | 59.65 | 99.99 | 23 | 8: text "New Folder", ink right edge |
| note | yes | 92.23 | 99.85 | 91.81 | 99.74 | 91 | 16: button "Back", ink right edge |
| note-new | yes | 92.28 | 99.90 | 91.90 | 99.85 | 82 | 16: button "Back", ink right edge |
| open-with-key | yes | 8.07 | 8.30 | 11.61 | 11.93 | 17 | 52.5: button "Choose your key", ink right edge |
| open-with-key-name | yes | 10.31 | 10.44 | 16.12 | 16.25 | 25 | 10: button "Cancel", ink y |
| pending | yes | 12.39 | 1.48 | 14.48 | 2.85 | 62 | 9: button "Discard", ink right edge |
| picture-gallery | yes | 47.58 | 47.28 | 70.46 | 70.47 | 96 | 59.5: button "Upload a picture", ink x |
| rename-folder | yes | 57.79 | 98.89 | 59.38 | 99.29 | 29 | 10.5: text "Rename Folder", ink right edge |
| rename-vault | yes | 27.52 | 27.56 | 32.18 | 30.35 | 48 | 38.5: text "Do not forget the new name. It is the , ink right edge |
| second-device | no | | | | | | |
| secret | yes | 1.48 | 1.69 | 2.90 | 3.31 | 60 | 65: text "Test API", ink y |
| secret-new | yes | 6.95 | 25.23 | 9.39 | 26.29 | 70 | 65.5: text "Private key or mnemonic", ink right edge |
| settings | yes | 8.73 | 25.40 | 12.31 | 26.84 | 105 | 373: switch "SSH agent", ink x |
| settings-bottom | yes | 7.03 | 23.76 | 9.65 | 24.84 | 99 | 26: text "Adds a second device. Needs only the n, ink right edge |
| settings-middle | yes | 8.37 | 25.00 | 11.32 | 26.21 | 89 | 80.5: text "Use retired logins as decoy", ink right edge |
| sharing | yes | 15.70 | 24.15 | 18.85 | 24.99 | 91 | 32: button "Cards, 0 of 1 shared", ink right edge |
| sharing-logins | yes | 17.31 | 24.52 | 22.07 | 26.39 | 98 | 235: text "pineforum.example", ink right edge |
| site-accounts | yes | 1.58 | 1.61 | 3.02 | 3.07 | 19 | 62: text "harbour.example", ink y |
| ssh-new | yes | 6.87 | 23.50 | 9.34 | 24.48 | 70 | 137: field "Public key", ink x |
| wifi | yes | 2.42 | 2.43 | 4.64 | 4.67 | 76 | 581.5: text "TestNet", ink right edge |
| wifi-new | yes | 5.09 | 28.66 | 7.59 | 29.34 | 50 | 21: text "Notes", ink y |

## Not compared, and why

- `keep-backup`, `second-device`: they need the new code's picture saved by the save panel and read back. `import-passwords`: needs the open panel. I drive no system panel.
- `picture-gallery`: Blood's thumbnails were still blank 15 seconds after the page opened, at both sizes. Layout is compared, the pictures are not. Whether they come later, or never in my copy, I did not find out.
- Pointer over and press on the **toolbar** in Swift: the test window was not active and its glass kept the dark look after the switch, so I judged none.
- Input states: light and dark pictured, measured in the light, at 900 only. Files' menus, drag and drop, the camera, Touch ID, scrolling by the wheel: not done.
- secret-new and ssh-new in Blood were opened from the locked home, because of 14.
- `help` on list and home: whether a "?" shows depends on what was read before; not listed as a difference, though the TSV has it ("Help: Your vault").
- In the dark, only colours are in the TSV; places are the same as in the light.

## Files

`parity-mac/differences.tsv` (state, theme, look, element, property, swift, blood, delta), made by `scripts/compare.py`, the `input:` lines by hand from pictures; 300 Blood pictures named as the references; `scripts/`.
Not kept here: the four `login-code` pictures, because they show a (made-up) one-time code. Seen by the way: a press through accessibility on a button that is scrolled out of sight answers "pressed" and does nothing in Blood.
