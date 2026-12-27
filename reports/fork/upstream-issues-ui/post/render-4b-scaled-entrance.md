Title: [ui] A scaled entrance beside `fade_enter` and `enter_dy`
Labels: enhancement

**Problem**
`Style.fade_enter` and `Style.enter_dy` describe how a node appears. There is no counterpart for scale, which sheets and popovers commonly use. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
`Style.enter_scale: f32 = 1.0`: a node enters from this scale about its center, under the same `transition` as the other two, and leaves the same way.

**Alternatives**
Animating width and height, which lays the content out again in each frame.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.
