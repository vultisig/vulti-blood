Title: [ui] A countdown that the host runs without frames
Labels: enhancement

**Problem**
A ring with the remaining seconds in it, as shown beside a one-time code, costs a frame of the whole window each second. That keeps the window's Metal memory resident for as long as it is on screen: some 170 MB, let go 1 to 1.5 seconds after the last frame (M5 Max, macOS 26.6). Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
`View.countdown`: `left` of `period` seconds as a ring with a number. While nothing lies over it the host runs it by the clock in a small layer of its own, and a second that passes brings no frame.

**Alternatives**
One frame a second.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.
