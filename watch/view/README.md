# Watch view

A standalone Blood view for the watch status and unlock invitation screens.
The host owns the paired session, all device checks, native lifecycle and
localization. The package has no storage, radio or key services.

## Host use

- Create a fresh `watch_view.Model` for each presentation. Set the screen
  and the localized title and version. The status screens default to the
  English titles from `watch_layout`. An invitation needs its complete
  question, a localized Accept name and a fresh, nonzero revision.
  Supply ordinary display text only. Revisions distinguish presentations
  and carry no authority.
- Set `model.bounds` to a `watch_view.Bounds` with the full surface width,
  height and safe-area insets in logical points. Leave `round` false for
  rectangular screens. Reserve system overlays such as a clock in the insets.
  Set `model.title_size` to the host's scaled title size. Request a redraw
  when these change. The host translates its own events into these values.
- Use `watch_view.draw` and `watch_view.on` with a `ui.Scene<watch_view.Action>`.
  The scroll viewport clips content to the safe area. On circular displays
  it also keeps controls inside the rim. The toolkit wraps translated text
  and centers one 56-point confirmation button below the question.
  Dismissal belongs to the host. Leaving the view never implies acceptance.
- The view draws a circled check for Ready, an open lock for Unlocked,
  a paper plane for Code sent and a warning triangle for No wrist sensor.
  These decorative paths use the Blood canvas. The localized title carries
  the status for screen readers.
- Drain `watch_view.take` after event dispatch. It consumes one request.
  The host must recheck the current invitation, revision, eligibility,
  foreground, wrist, lock and proximity before acting. Drop the model
  on suspension or a change of eligibility. The no-sensor and status
  screens never emit decisions.

## Offline Linux tests

Use the matching Blood 0.0.25 compiler, std store and local toolkit clone.
The script copies the watch sources and toolkit into an empty directory.
The view package depends only on `watch_layout` and `ui`. The test uses no
phone app, credentials, platform SDK or watch.

```sh
export BLOOD_SRC=/path/to/blood BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_JOBS=1
W=$(mktemp -d /workspace/watch-view.XXXXXXXX)
sh watch/view/workspace.sh "$W"
(cd "$W" && blood test view)
```

The tests use a fake shell and outline text on round and rectangular
displays. The rectangular fixture is a layout check only. Native watchOS
hosting, device rendering, localized measurements, accessibility and
crown input still need platform checks.

## Presentation checks on Linux

Patched Blood 0.0.25 at `f81cf33e` with std `e480e909` passed all seven
layout tests in debug and release. The standalone Activity passed 18
lifecycle checks. A synthetic gallery rendered the five Wear fixtures
with the Linux toolkit at `20314d4b`. The top row used 320 × 320 logical
points, round insets and larger text. The lower row used 320 × 180
points with default text. The host recorded 50 strokes and zero images.

At 2× scale the only confirmation circle in each row measured 112 × 112
pixels, centered in its cell. The four status icons were centered as well.
The old gallery failed the new color check because it used the same white
shield in every state. The Linux render used the same drawing code before
`status_icon` became public for the web demo. These checks do not exercise
a paired watch or native watchOS host.
