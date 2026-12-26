Title: `ui` on macOS: report dark mode, reduced motion and increased contrast
Labels: enhancement

**Problem**
`WindowSpec.theme` and `WindowSpec.motion` are the app's to set, but an app cannot learn what the system asks for. `HostCap.ReduceMotion` is reserved and not implemented. On dev the Windows host has an appearance query (#6669); macOS has none.

**Proposed behavior**
A call for the current values, usable before the first window opens so that the first frame is right, and a message on each change:
```
let look = ui.system_appearance() ?? ui.Appearance {}
sh.on_system { ev => .Sys { ev } }     // SystemEvent.Appearance { look }
```
with `dark`, `reduce_motion`, `increase_contrast` and `reduce_transparency`.

**Alternatives**
Polling `defaults read -g AppleInterfaceStyle` from a timer.
