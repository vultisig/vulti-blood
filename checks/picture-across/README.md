# A key hidden in a picture on one kind of machine, read on another

Test keys alone: each picture's key stands in its file's name.

| | |
|---|---|
| `cross.c` | `write`: gallery pictures of six shapes with a key in each; `read`: is it the key that the name says |
| `pictures/` | made on Linux x86-64 by `cross write`, as JPEG 90 and three as PNG |
| `mac.sh <library folder> <new folder> [how many]` | a Mac reads those, makes its own, reads them, also through a JPEG of 60, and leaves `back/` to be read on Linux |
| `other_libm.c` | a C library that gives half of its results one place up or down, by `-Wl,--wrap`, on Linux: stands for one that rounds otherwise |

The bytes of a hidden picture depend on the C library's `exp`, `cos` and the like, so they differ between kinds of machine. What has to be the same
is the key that is read.
