# Native list and page toolbars

The Mac and iOS window callbacks place regular system glass behind the Lock,
tools and Search controls in the vault list. Full pages reuse the same views
for Back, Open site and Edit or More. A missing control releases its slot.
On iPhone and iPad, Backup, Sharing, Help and helper permissions use
the same Back material as Settings. Rename and the standalone key form
omit it. On Mac the list toolbar remains behind the Settings sheet.
Blood measures the localized labels, draws the content and owns
the actions and accessibility tree. The package uses the existing Blood objc
bindings and system frameworks. There are no new third-party runtime packages.

If UIKit detaches just the toolbar background, the next live frame
rebuilds the control materials above its replacement. An attached
background and its controls stay in place during ordinary redraws.

When Reduce Transparency is on, the next live frame removes the material
views and uses the opaque Blood toolbar. The Mac also uses that toolbar if
the accessibility setting cannot be queried.

On iOS 26 the effect view requests UIKit's capsule corner configuration
so the system draws the rim and shadow. When either the factory or the
view setter is unavailable, the Core Animation layer clips at half the
control height. A 44-point iPhone list control uses a 22-point radius.
A 36-point page button uses an 18-point radius. A reused material
updates its corners on a height change.
Check both the circular icons and the wide Search field in each appearance.

Older systems use native materials. AppKit provides a clipped header material
through NSVisualEffectView. UIKit provides system ultra-thin material through
UIBlurEffect. A missing glass selector or failed glass allocation also tries
this path. If both effects are unavailable, a view cannot be attached or a
translation overflows, the host removes the native regions and Blood draws
its normal fill. Walks and other platforms always use that fill. The live layout
leaves only the toolbar band transparent. The list body, banners, phone safe
areas, menus, Settings panel and dimming layer remain in the Metal pass.

The Back and More buttons have 36-point faces. For the 460 and 900 point
Swift login fixtures, a 41-point Edit face and an eight-point gap put the
button centers at the measured accessibility coordinates. The frames include
hit padding. The tests check centers only, without comparing rendered pixels.
At iPhone list widths up to 440 points the Lock and tools materials
are 44 points high. Search has its own row. With active search in a
narrow window, only Lock remains at the top on both macOS and iOS.
Phone page actions have larger touch and accessibility frames around
their 36-point faces.
On iOS the 44-point targets use a four-point leading inset inside
the safe area. On Android the 48 dp targets use a six dp inset.
The gap between the compact buttons accommodates both targets.
When the wider toolbar has room for the full group, Sort, Show and
Settings share one 36-point-high material. Inbox is in the footer. Each visible control has a 44-point square
target on iOS or a 48 dp square target on Android. The desktop group
keeps its original spacing. The scene tests in `bar_target_tests.blood`
check hits at the edges of compact and grouped controls.
iOS follows the Reduce Motion preference delivered by BloodView.

Run `blood test apple_glass` in the assembled Apple workspace for geometry.
This does not exercise the Apple compositor. Verify the following on unsigned
test builds with generated fixtures before accepting the visual change.

* Compare dark and light against the Swift toolbar at the same logical size.
  Check the rim, shadow, label contrast and press feedback. This implementation
  places the glass behind the Metal surface. It cannot sample list pixels drawn
  above it. Check the scrolling reference for any overlap requiring another layer.
* Move from a login with Open site and Edit to a file, note and health
  page. Check Back and the trailing controls for stray glass or a second
  fill. Repeat with a long translated Edit and a deleted entry.
* On Mac, resize the list while Settings is open. Check the width underneath,
  the three window buttons and the Help window. Close and reopen both windows.
* On iPhone and iPad, check safe areas, keyboard transitions, expanded Search,
  resizing, backgrounding and the app-switcher cover. On older iOS,
  go from the narrow list to a detail page and back. Check the
  corners of Lock, Back and the trailing buttons at both heights. Switch between the list
  and other screens and check for stale views.
* Test VoiceOver, Reduce Transparency and a pre-26 OS. Verify one accessible
  action per control, rounded clipping and material contrast on older systems. Measure frame time and
  memory against the baseline.

From the repository root, run `checks/apple-glass/test.sh [scratch-parent]` for synthetic
effect selection in debug and release. The check extracts both factories
and substitutes Blood test bindings for Objective-C lookup and dispatch.
It covers missing classes, selectors, allocation and layer failures, plus attachment to the wrong container.
It also checks which Settings pages draw Back using the app's page types.

Run `BLOOD_SRC=/path/to/apple-blood checks/apple-glass/feedback.sh` from
the repository root. Expect four tests in debug and four in release
for each platform. The check uses the actual macOS and iOS target declarations
with the pinned color implementation and a minimal style record. It checks
the red palette, different dark row colors, hover and press feedback.
Use the archived Swift images in `reports/handoff/mac/ui/reference` for
geometry only. They predate the switch from amber to red. The light and
dark primary colors are `#B3122A` and `#FF4A55` before compositing.
Compare rendered material against red Swift captures on Apple hardware. It
also checks whether the list exposes Add under a sheet. On a phone,
open Settings, a form and the scanner at narrow widths. Check the
lower corners for any part of Add behind Done. Dismiss each sheet
and verify Add returns with its menu and accessibility action.

Run `checks/apple-glass/arrival.sh <assembled-Apple-workspace> [scratch-parent]`
to check touch and control positions over successive frames. On first display
the native toolbar stays fixed. When the page content changes under an
existing toolbar, the body can slide independently. Reduce Motion keeps
both stationary. On hardware, record the transition from list to detail
and back, and check that labels stay centered on the material throughout.

## Bottom Search on iPhone

With the keyboard or a software-key banner visible, Search follows the
remaining list height. At widths through 440 points the field has a
48-point material inset by 28 points per side. Blood converts the same
dock color used under the home indicator to sRGB for the UIKit backing.
The backing ignores touches. Replacing it retires only the Search view.
A light or dark appearance change also replaces this backing.

The centered empty editor keeps the painted fill. So do hosts without
native materials and layouts too short for all three fixed rows. Check
both appearances, Reduce Transparency, keyboard show and hide, rotation
and navigation to Settings and back on the device. The focused outline
and Clear should track the capsule. Check that the dock and status row
meet without an extra stripe, and that neither remains on a detail page.

## iOS toolbar background

Blood supplies the surface color for a plain UIKit view under the top
controls. The same theme drives Metal and UIKit on the next live frame.
Switching themes removes the previous backing and reinserts its controls.
A missing tint keeps the opaque Blood toolbar. Check appearance changes
with the list and detail visible and after resuming from the background.
