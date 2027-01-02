# How long hiding the key in a picture takes, and what on

2 January 2027, the core of c2bf1e54a (27.15). A made-up key in one of the app's own pictures; the result is 2048 points on its longer side. Android's x86-64 build ran straight
on a Linux machine, with Android's C library linked in, no emulator: four cores of a shared Xeon at 2.6 GHz.

| Build and machine | Picture | Hide | Read back |
|---|---|---|---|
| Android x86-64, other work beside | 2048 x 1536 | 103 s, 106 s | 1.8 s, 2.1 s |
| ordinary Linux x86-64, the same work beside | 2048 x 1536 | 88 s | 1.5 s |
| Android x86-64, other work beside | 2048 x 2048 | 128 s | 2.5 s |
| Android x86-64, less beside, a profiler on it | 2048 x 1536 | 70 s | 1.4 s |
| the finished app on an x86-64 Android 14, a runner's four virtual cores | the app's | 400 s, 638 s | about 30 s |
| the Pixel, arm64 (recorded before, Mac queue 190) | the test's | 31 s | |
| a Mac (recorded before, `handoff/mac/first-build-signed.md`) | the app's | under 6 s | |

So it is the work itself and not the x86-64 half. The key is hidden, and then the picture is damaged in every way that a key must survive and read each time; a strength that
fails one is given up for the next. Of 6,093 looks at the running threads 45 % were in `image.Gray.sample` and 38 % in the blur: 83 % goes to making the damages. Reading the
key in them is about 11 %. No half-width float, no PNG and no drawing of the picture is among it. The record has our time at 1.18 times the Rust's (`reports/mac/speed.md`).

To be faster, those two functions are where to look; their sums must stay what they are, or the picture does. Not measured: 27.17 on the owner's Pixel, an arm64 Chromebook, and
where in the 400 s of the runner the emulator's own share lies.
