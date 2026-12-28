# Watch home layout experiment

Run `blood test` here with Blood 0.0.23. This package is independent of
the desktop UI and watch engine. It does not replace the current SwiftUI
target. There is no pairing, authorization, or storage code in this package.

The host selects a screen and resolves `title` through the existing word
table, including the phone placeholder. It passes the measured line block
height and content dimensions in points to `home`. Draw the title centered at
`label`. An invitation has two circular button centers, each with diameter
`DIAMETER`. Status views have a shield and a version label instead. If the
content exceeds the available height the host must allow scrolling. No
layout is returned if the width cannot contain one full button or if
height measurements are nonpositive.

The 208 × 248 point fixtures use the 416 × 496 PNGs in
`reports/handoff/ios/watch-2/shots-blood/`. The invitation circles span
pixels 76–187 and 228–339 horizontally and 229–340 vertically. For all
three status images the shield spans 175–241 and 159–239. Tests use
synthetic text measurements and a two-point tolerance for status ink.
Stacking and scrolling on very small viewports are proposed behavior.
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
The 44 dp shield and spacing approximate the image. Compact diameter,
chin, wrapped text and invitation tests are synthetic. Actual font
measurement, TalkBack, scrolling and touch remain device checks.
