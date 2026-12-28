# Native list toolbar

The Mac and iOS window callbacks place regular system glass behind the Lock,
tools and Search controls in the vault list. Blood draws the content and owns
the actions and accessibility tree. The package uses the existing Blood objc
bindings and system frameworks. There are no new third-party runtime packages.

The app keeps its normal fill for walks and other platforms. If a class or
effect is missing, a view cannot be attached or a translation overflows, the
host removes its regions and the app uses the same fallback. The live layout
leaves only the toolbar band transparent. The list body, banners, phone safe
areas, menus, Settings panel and dimming layer remain in the Metal pass.

Run `blood test apple_glass` in the assembled Apple workspace for geometry.
This does not exercise the Apple compositor. Verify the following on unsigned
test builds with generated fixtures before accepting the visual change.

* Compare dark and light against the Swift toolbar at the same logical size.
  Check the rim, shadow, label contrast and press feedback. This implementation
  places the glass behind the Metal surface. It cannot sample list pixels drawn
  above it. Check the scrolling reference for any overlap requiring another layer.
* On Mac, resize the list while Settings is open. Check the width underneath,
  the three window buttons and the Help window. Close and reopen both windows.
* On iPhone and iPad, check safe areas, keyboard transitions, expanded Search,
  resizing, backgrounding and the app-switcher cover. Switch between the list
  and other screens and check for stale views.
* Test VoiceOver, Reduce Transparency and a pre-26 OS. Verify one accessible
  action per control and the older-system fallback. Measure frame time and
  memory against the baseline.
