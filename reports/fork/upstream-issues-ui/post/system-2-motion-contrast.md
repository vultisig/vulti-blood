Title: [ui] macOS: report reduced motion, increased contrast and reduced transparency
Labels: enhancement

**Problem**
`WindowSpec.motion` is the app's to set, but on macOS an app cannot learn what the user asked for in the accessibility settings. `HostCap.ReduceMotion` is reserved and not implemented there. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
The three values, readable before the first window opens so that the first frame is right, and a message on each change. If there is to be one call for the light and dark appearance, they fit in the same value.

**Alternatives**
Reading the defaults from a timer.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.

Related: #2553 (light and dark on macOS), #438 (reduced motion on Windows).
