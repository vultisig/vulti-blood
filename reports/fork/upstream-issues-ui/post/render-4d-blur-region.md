Title: [ui] macOS: limit the backdrop blur to the frosted quads
Labels: enhancement

**Problem**
When a frame has any frosted quad, the blur passes in `pkg/ui/mac/metal_mac.m` run over the whole window at half-point resolution, even for one small capsule. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
Scissor the passes to the texels under the frosted quads plus the reach of the kernel.

**Alternatives**
None for an app.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.
