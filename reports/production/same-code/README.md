# Sums of Android's libraries, for a build made elsewhere

What `release/elsewhere.sh` holds a Mac's library against, so that no library has to be published. A list stands for one library of the Linux build: its sum, one for
each section (for each object in an archive), one for each function, whose name is a sum as well. Written by
`checks/packages/same_code.py --list LIBRARY [NAMED] --may-differ checks/packages/may-differ.txt` (the watch: `may-differ-wear.txt`). Each new version has its own lists.
A build is held against the list that is in this repository for its commit, as git fetched it, never against one that came with a library.

    sh release/elsewhere.sh phone OUT reports/production/same-code/27.15-phone.txt
    sh release/elsewhere.sh wear64 OUT reports/production/same-code/27.15-wear64.txt

| List | Of | Made |
|---|---|---|
| `27.15-phone.txt` | `work/ws/libapp.so` of the release build of c7461c6aa, `f21de285…`; its .apk and .aab are the release session's, byte for byte | 2 January 2027 |
| `27.15-wear64.txt` | the watch core for arm64 of c7461c6aa, `3b24ac4d…`, built with the same compiler and LLVM by `mac/blood-ffi/build.sh`; not held against the release session's | 2 January 2027 |

None yet for the watch's armv7 half: its compiler was not on the machine that made these. Nothing here was compared on a Mac yet.
