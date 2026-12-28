# Watch view

A standalone Blood view for the watch status and unlock invitation screens.
The host owns the paired session, all device checks, native lifecycle and
localization. The package has no storage, radio or key services.

## Host use

- Create a fresh `watch_view.Model` for each presentation. Set the screen
  and the localized title and version. The status screens default to the
  English titles from `watch_layout`. An invitation needs its complete
  question, localized Cancel and Accept names and a fresh, nonzero revision.
  Supply ordinary display text only. Revisions distinguish presentations
  and carry no authority.
- Feed resize, edges and text-scale events to `watch_view.observe` before
  dispatching the corresponding window events. Keep the latest bounds
  across model replacements. A geometry change should request a redraw.
  On Android the UI toolkit reports the full surface in dp, rounded display
  flag and insets. Pass a rectangular surface and its safe area for a
  rectangular watch. The host keeps system overlays and the clock.
  For Android, include the staged `res/drawable/symbol_lock_shield_fill.xml`
  in the watch resources for the shared Vulti shield.
- Use `watch_view.draw` and `watch_view.on` with a `ui.Scene<watch_view.Action>`.
  Keep focus on BloodView to receive rotary input. The scroll viewport
  clips content to the inscribed area. The toolkit wraps translated text
  and stacks the decision buttons when a pair would not fit.
- Drain `watch_view.take` after event dispatch. It consumes one request.
  The host must recheck the current invitation, revision, eligibility,
  foreground, wrist, lock and proximity before acting. Drop the model
  on suspension or a change of eligibility. The no-sensor and status
  screens never emit decisions.

## Offline Linux tests

Use the matching Blood 0.0.25 compiler, std store and local toolkit clone.
The default toolkit commit includes rotary input and ViewBounds. The script
copies the watch sources and toolkit into an empty directory. It does not
build the phone app or require any credentials, SDK or watch.

```sh
export BLOOD_SRC=/path/to/blood BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_JOBS=1
W=$(mktemp -d /workspace/watch-view.XXXXXXXX)
sh watch/view/workspace.sh "$W"
(cd "$W" && blood test view)
```

The input tests use a fake shell and outline text. Device rendering, actual
localized measurements, accessible names, crown movement, and integration
with an Activity still need a watch host.
