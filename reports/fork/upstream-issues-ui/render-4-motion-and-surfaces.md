Title: `ui`: easing curves, a scaled entrance, and one switch for translucent surfaces
Labels: enhancement

**Problem**
- `ui.motion.Spring` is the only curve for `Style.transition`. Designs also use ease-out, ease-in-out and linear with a fixed duration.
- `fade_enter` and `enter_dy` have no counterpart for scale, a common entrance.
- `frost` and `glass` are set by hand on every `Style`. Nothing turns them off together or follows the system's reduced transparency and increased contrast.
- The macOS backdrop blur covers the whole window even for one small capsule.

**Proposed behavior**
- `ui.motion.eased(.Out, 0.2)`, accepted wherever a `Spring` is.
- `Style.enter_scale`.
- One value that turns named surfaces into styles for the current settings.
- Scissor the blur passes to the texels under frosted quads plus the kernel's reach.
