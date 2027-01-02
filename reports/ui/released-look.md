# The look: the released app's gold, everywhere

Since decision 110 there is one look on every platform and in every build, test and trial ones too: the released app's. Vulti Blood differs from it by its name alone. The red of decisions
90 and 108, the switch between the two (`release/look.py`, `LOOK`) and `release/gold` are gone.

| What | Where it comes from |
|---|---|
| Screens, all platforms | `blood/ui_app/screens/tones.blood`: the released palette (Common.swift:292), which follows the colour of the vault in front, all eight; gold where nobody chose one |
| What macOS mixes (boxes, rules, greys) | the same file, at the strengths of the reference pictures: surface, box, rule, word and accent are within 2 of 255 of them, light and dark (`tests/tones_tests.blood`) |
| Icons: Mac, iPhone, Android, Windows, Linux, extension, the page | the released app's own files in their places in the tree, put there by `release/icons.py VULTI`; `--check` compares. Linux's small sizes are made from its 512, the page's from the iPhone's |
| Extension: popup, badge | `blood/ext/browser`, the released popup's colours but for the darker grey |
| Watches | the released app's own look and icon, untouched; on Wear only the version's text is ours (`wear/version-said.py`) |

`checks/brand.sh` holds every icon to the gold set, and finds any of the red look's colours left in a source. `checks/brand-broken.py`: 13 broken copies, each found. `release/worn.py` holds a
finished package to the same, and `checks/worn-broken.py` that.

A vault that has no colour of its own was red and is gold now, in the app, its popup and AutoFill's panel. Nothing on a device is changed by that; a person who chose red keeps red, the
released app's, which is paler.

## Pictures

![icons](released-look/icons.png)
![the computer's page](released-look/desktop.png)
![the phone's page](released-look/phone.png)
![the extension's popup](released-look/popup.png)

The icons are the files that each package takes. The pages are drawn by the wasm build of the same screens, and the one that stands beside them is the released app on a Mac (27 December, its
Swift source in a test build). No Mac, phone or Windows machine has drawn these.

## What still differs from the released app

- The quieter words are darker in the light theme: the owner found the released ones hard to read (31 December).
- The home page's rings, stars and tinted sky are Vulti Blood's drawing, in the vault's colour.
- In Help, the ring that shows what to click is red: it is a pointer and no brand.

## Add watch (27.8)

Settings > Devices has "Add watch" in a box of its own, on a phone alone and until a watch helps the vault. Its page says what is missing (no watch
paired, Bluetooth off on Android, Vulti not on it on an iPhone) and what to do. "Add device" goes straight to a phone or computer. The joining itself is
as it was. Drawn by the web build with each phone's words and made-up states of the watch; no phone has drawn these.

![iPhone](released-look/add-watch-iphone.png)
![Android](released-look/add-watch-android.png)

## Add device: a device or a watch (27.9)

One button in Settings > Devices, and a page with two choices. What stops with another device stands on its card (it stood under the button before). A
computer shows the watch, quiet: it is added from a phone. This replaces the box "Add watch" of 27.8. Drawn by the web build, as above.

![phones](released-look/add-device-phone.png)
![computers](released-look/add-device-computer.png)
![German, Japanese, Polish, French](released-look/add-device-languages.png)
