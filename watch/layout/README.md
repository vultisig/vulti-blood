# Watch home layout experiment

Run `blood test` here with Blood 0.0.25. This package is independent of
the desktop UI and watch engine. It does not replace the current SwiftUI
target. There is no pairing, authorization, or storage code in this package.

The host selects a screen and resolves `title` through the existing word
table, including the phone placeholder. It passes the measured line block
height and content dimensions in points to `home`. Draw the title centered at
`label`. An invitation has one confirmation button of diameter
`DIAMETER` centered beneath the question. Status views have a distinct
icon above the title and a version label below it. Scroll vertically
when the content exceeds the available height. No layout is returned
if the width cannot contain one full button or if height measurements
are nonpositive.

The 208 × 248 point fixtures retain the text and icon positions from
the earlier 416 × 496 PNGs in `reports/handoff/ios/watch-2/shots-blood/`.
The centered confirmation replaces the pair in those images. Tests
use synthetic text measurements and allow two points for status ink.
Rendering, localization, VoiceOver, and interaction need watchOS checks.

## Wear OS round screens

The Wear experiment leaves the Kotlin app and its wrist checks in place
(`reports/wear/plan.md`). Pass the physical display diameter and system
insets in dp to `round_view`. Measure the localized `wear_title` at the
returned width and pass its wrapped height to `wear_home`. Translate the
drawing and hit targets by the viewport origin. Clip to that viewport
and scroll vertically up to `content_height - height`. Return no view if
a full decision target cannot fit. The sensor-unavailable state offers
no action. The host alone decides when an invitation can be displayed.

The 384 × 384 screenshot in `reports/wear/wear-os-4.png` shows the
unavailable sensor. For that fixture the assumed density is 2 px/dp.
The status icon occupies a 44 dp square. Compact diameter,
chin, wrapped text and invitation tests are synthetic. Actual font
measurement, TalkBack, scrolling and touch remain device checks.
