# Order

**First batch**, most use to them first:

1. **01** false refusal, a regression from 0.0.22. Small, certain, theirs to want. A new issue that names 789 and 868.
2. **02** wipe call dropped. A documented guarantee not kept, with the cause named.
3. **03** `BLOOD_RELEASE_CC` ignored for a cdylib. Small and certain.
4. **05** optimized listing for libraries.
5. **04** Swift generator calls an export twice.

**Second batch**, after answers to the first: 06, 08, 07, 09, 10.

**12** short texts that `zeroize` cannot reach (`repro/short-text`): a draft of 26 December, not reviewed, not posted. Its duplicates were not looked for: this session cannot open upstream's issues.

**13** arm64 masks built a lane at a time (`repro/neon-mask`): posted by the Mac on 27 December as #8569, in its FIRST version, whose cause was wrong. `13-neon-mask-lanes.md` is the later text and was not posted; `13-comment-for-8569.md` is the correction, one comment, waiting for the owner's word.

**Not written, and why**

- The inlining regression of 0.0.23: fixed on dev.
- Helper chains cut by the inliner: we have a unit test of the compiler's internals that shows it, but no small program; the older sighting did not come back here.
- arm64_32 watches: refused on purpose by their message; asking adds little.
- 128-bit integers, named array lengths, `priv` within a package, XChaCha20 (their #1575 exists, by the older draft): wishes without a fault. Hold.
- A trapped export returns 0: documented, and their own Swift generator lives with it.

Each reproducer is in `repro/`; `run.sh` ran them all on v0.0.23, dev 20de4302, 76481469 and f80a1fe2, 26 December (`out-*.txt`): the same results. The sentences of the comment for 950: `repro/trap-claims/`. If dev has moved on when these are posted, run it again and put in the new commit.

**14-changed-element-is-a-copy** (27 December): a DRAFT, not cleared and not in `post/READY`. Run on 0.0.22, 0.0.23 and 0.0.25, not on dev. Upstream's issues were not searched from here. Words for the Mac: "index clone", "silent copy", "implicit clone", "mutate element", "bound element", "move_from_index", "unmarked_copy".

**15-target-arm64_32-watchos, 16-target-android-armv7** (27 December): DRAFTS for the owner's word, not in `post/READY`. 15 asks whether they would take it, since they refuse it on purpose. Checked against 0.0.25 and dev by reading; the 14 instructions were tried with clang 18. Upstream's issues were not searched from here. Words for the Mac: "arm64_32", "ILP32", "watchOS", "Series 8", "armv7", "armeabi", "32-bit ARM", "Wear OS".

**14, 15, 16 at the Mac, 27 December, on the owner's word** (upstream's open and closed issues searched with the words above; dev read at `57d70678`):

- **15 POSTED** by vulti-admin: https://github.com/anomalyco/blood/issues/9037 . No issue found for `arm64_32`, `ILP32`, `watchOS`, "Series 8", "Apple Watch" or `watchos-arm64` that asks for it. dev `57d70678` still refuses the target with the same message (`compiler/drive_core/toolchain/link_apple.blood`); the draft's commit was changed from `fa9bf527` to `57d70678`, nothing else. The label was sent and not set (an outside account cannot set labels).
- **14 NOT posted: already covered** by upstream's open https://github.com/anomalyco/blood/issues/649 ("`let p = v[i]` on a non-Copy struct makes a silent deep copy, so writes through `p` are lost": its third program is a push to the copy's `Vec`; it asks for a refusal, an alias or a warning). Also open and near: https://github.com/anomalyco/blood/issues/6471 (a lint for a changed copy that is lost) and https://github.com/anomalyco/blood/issues/6929 (the same behind an `if`, a second name, a read parameter). New in our draft would be only that the same element from `for` is refused. The reproducer was therefore not run on dev.
- **16 NOT posted: already covered** by upstream's open https://github.com/anomalyco/blood/issues/8869 ("Android armv7 target", opened 27 December by another user, with a patch). Near: https://github.com/anomalyco/blood/issues/118 (32-bit ARM Linux, open, five comments on the same C ABI and pointer-width work). dev was not checked for this one.

**19-windows-write-all-reach** (30 December): a DRAFT for the owner's word, not in `post/READY`. Run on upstream's 0.0.23 and 0.0.27 for both targets, on a Linux host; our 0.0.25 fork accepts it too, upstream's own 0.0.25 was not run, nor dev. The commit that began it was not found; a184d478b (#5428) rewrote that path of std between the two and is a guess. Upstream's issues were not searched from here. Words: "write_all", "win_write_all", "host_reach", "service_wiring windows", "Stdio Tty layer".

**20-export-frame-wait-slices** (30 December): a DRAFT for the owner's word, not in `post/READY`. Run on upstream's 0.0.27 only, not on dev; upstream's issues were not searched from here. Before posting, put the program into the text in place of `repro/export-wait`. Words: "cancel_poll_trackable", "PARK_CANCEL_SLICE_NS", "20 ms", "export frame", "cdylib idle CPU", "wakeups".
