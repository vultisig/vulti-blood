# The look under the released name

A build that takes the released app's place (`VB_KIND=release REPLACES_RELEASED=yes`) looks like the released app: its gold, its icons, its labels. Every other build, test and trial ones
too, is Vulti Blood's red, as before. The Mac's dry run of that build (`VB_DRY_RUN=yes`) is gold too. One switch: `release/names.py`, `look()`, by the same two variables that give the name.

| What | Where it comes from |
|---|---|
| Screens, all platforms | `app.own_name.LOOK`, written in with the name; `blood/ui_app/screens/tones.blood`: the released palette (Common.swift:292), which follows the colour of the vault in front, all eight; gold where no colour is kept |
| What macOS mixes (boxes, rules, greys) | the same file, at the strengths of the reference pictures: surface, box, rule, word and accent are within 2 of 255 of them, light and dark (`tests/tones_tests.blood`) |
| Labels | decoy red, shared green, errors orange-red, warnings amber (the vault's own accent in any vault but the gold one), as released |
| Icons: Mac, iPhone, Android, Windows, Linux, extension | `release/gold`, the released app's own files; `release/look.py file PATH` gives a packager the one it is to take. Linux's small sizes are made from its 512 |
| Extension: popup, badge | `release/look.py extension`, the released popup's colours, put into the staged copy |
| AutoFill's tint | `vulti_fill_tint`: the released red for a red vault, the rest is the same in both |
| Watches | the released app's own look stays (`wear/red.py` and `watch/brand-watch.py` then change no colour) |

`checks/brand.sh` holds both sets, that each red icon has its gold twin, that the popup's accents are the app's in both, and the switch itself.
`checks/brand-broken.py`: 13 broken copies, among them one of each set in the other's place, and each is found.

## Side by side

Ours are drawn by the wasm build of the same screens. The released app's are the Mac pictures of 27 December (`reports/handoff/mac/ui/reference`): the released Swift source in a test build, not 26.9
itself. The palette, the icons and the popup were compared with the source of 26.9 and are the same.

![light](released-look/desktop-light.png)
![dark](released-look/desktop-dark.png)
![phone: no picture of the released phone app is in the repository](released-look/phone.png)

## What still differs from the released app

- The quieter words are darker in the light theme than the released ones, which the owner found hard to read on 31 December.
- The home page's rings, stars and tinted sky are Vulti Blood's drawing, in the vault's colour.
- The Mac's icon is the released pictures in an `.icns`, so it has no dark or clear variant of its own; the released app has none either.

## Not seen

No Mac, iPhone, Android device or Windows machine has drawn it. To be looked at on a Mac first: the icon in the Dock and of the two extensions, the native bar's tint, and AutoFill's panel. The
iPhone's icon goes through `actool` from a catalogue there and not from the `.icon`. Android has no release build under the released name yet (`apk.sh` refuses it), so its icon was not packaged.
