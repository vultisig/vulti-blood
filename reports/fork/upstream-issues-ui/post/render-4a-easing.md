Title: [ui] Easing curves with a fixed duration for `Style.transition`
Labels: enhancement

**Problem**
`Style.transition` takes a spring (`ui.motion.Curve` has `Spring`, `Rate`, `Snap` and `Clamp`). Designs also ask for ease-out, ease-in-out and linear with a fixed duration. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
`ui.motion.eased(.Out, 0.2)`, accepted wherever a `Spring` is.

**Alternatives**
A spring without bounce. Its duration and shape only come near the design.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.
