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
- Set `model.bounds` to a `watch_view.Bounds` with the full surface width,
  height and safe-area insets in logical points. Leave `round` false for
  rectangular screens. Reserve system overlays such as a clock in the insets.
  Set `model.title_size` to the host's scaled title size. Request a redraw
  when these change. The host translates its own events into these values.
- Use `watch_view.draw` and `watch_view.on` with a `ui.Scene<watch_view.Action>`.
  The scroll viewport clips content to the safe area. On circular displays
  it also keeps controls inside the rim. The toolkit wraps translated text
  and stacks the decision buttons when a pair would not fit.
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
