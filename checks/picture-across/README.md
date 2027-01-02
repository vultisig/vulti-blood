# A key hidden in a picture on one kind of device, read on another

Test keys alone: each picture's key stands in its file's name.

| | |
|---|---|
| `cross.c` | `write`: gallery pictures of six shapes with a key in each; `read`: is it the key that the name says |
| `mac.sh` | a Mac, or its iPhone simulator, reads the pictures it is given, makes its own, reads them, also through a JPEG of 60, and leaves `back/` to be read elsewhere |
| `other_libm.c` | a C library that gives half of its results one place up or down, by `-Wl,--wrap`, on Linux: stands for one that rounds otherwise |
| branch `vulti-wip/picture-across`, `checks/picture-across/pictures` | 12 pictures made on Linux x86-64, as JPEG 90 and three as PNG |
| `blood/ui_app/tests/picture_across_tests.blood` | three small ones in the app's tests: a Mac's two and a Linux device's |

The bytes of a hidden picture are not the same on every system. `hide` takes the weakest strength that still reads after all its damages with a margin of
2.0, and the C library's `exp`, `cos` and the like, which round differently in the last place, move that reading. Gallery picture 1 with a key of
sevens: Linux and Android take strength 4 (57234bed8170dbd7), a Mac strength 3 (e8241b38f8f9b7b3); asked for strength 3, Linux makes the Mac's very
bytes. What has to be the same is the key that is read.
