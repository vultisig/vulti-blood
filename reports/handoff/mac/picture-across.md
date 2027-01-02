# A picture with a key in it, made on one system and read on another

Asked beside queue 207, 2 January 2027. Made-up key (sixteen sevens) and the app's own gallery pictures 0 to 11 at 2048 x 1536. No phone, no
real key, no person's picture. Mac: arm64. Android: an emulator of this session's own, Android 16, arm64, on the same Mac.

**Every picture was read by every program: 864 reads, 864 times the same key.**

| Made by, on the Mac and on Android | Read by, on the Mac and on Android | As made | As a shared photo |
|---|---|---|---|
| 26.9 (Rust, build 11's source), 27.6 (`60619c3ce`), `told-place` (`04fa1d0e6`) | the same three | 432 of 432 | 432 of 432 |

That is 6 makers x 6 readers x 12 pictures, twice. "As a shared photo" is 1080 pixels wide, JPEG at quality 60 (`sips`). "The same key"
is the key itself compared, not only "a key". A black picture, tried on the Mac with 26.9 and 27.6, gives no key.

## The bytes differ, and did in 26.9

`time.c` says its number "has to be the same on every machine". Picture 1: `57234bed8170dbd7` on the Pixel (queue 179's build) and on the
emulator (27.6), `e8241b38f8f9b7b3` on the Mac (27.6).

| Program | Gallery picture the same on both | Picture with the key the same on both |
|---|---|---|
| 26.9 | 11 of 12 | 8 of 12 |
| 27.6 | 12 of 12 | 7 of 12 |
| `told-place` | 12 of 12 | 7 of 12, each the same as 27.6's on that system |

Where 27.6 differs: one byte by 1 in pictures 0, 3 and 6; about 8 million of 12.6 million bytes in pictures 1 (most 54) and 7 (most 22). 26.9 has both
kinds too (pictures 2 and 4; 3 by one byte), and picture 5, whose gallery picture differs already. 26.9's gallery pictures are not 27.6's on the same system, 0 of 12.

The cause was not looked for. Same processor and same source, so the compiler's target or the system's mathematics library are the first places. A whole
picture that differs may be another strength chosen after a small difference: a guess, not shown.

## Time on the emulator

Picture 1, in turns, three each, 4 cores of a busy Mac: 27.6 4.42, 4.06, 3.73 s and 263 MB; `told-place` 2.94, 3.00, 3.41 s and 299 to 300 MB. Not the Pixel's.

## Not run

Linux, Windows, iPhone; a printed or photographed picture; pictures other than the gallery's; a second key; the Pixel itself.
