# The fork to upstream's 0.0.27: a plan

2026-12-30, written before `move-0.0.27-BRIEF.md`, which sets who does what and goes before this page where they differ (upstream's tag is merged in, not our commits put on one by one). Here: the conflicts by file. Counted with git against the tag v0.0.27 (30 December); nothing was built.
We sit on 0.0.25 with 12 commits in the compiler, one toolkit, and the target commits of `vulti/targets`. Upstream has moved 2,789 commits in two releases. It still has none of `@scrub`, the wipe at a trap, the constant-time marks, static libraries for Windows and Android, or Android on x86-64.

## In what order

1. **The compiler alone,** on a new branch `vulti/all-0.0.27` from the tag: our commits put on one by one, in their old order, not one merge. Each then has its own tests to say it still works, as on the way to 0.0.25.
2. **The targets** (`vulti/targets`) and the AES block on top. Ours that finds the futex number gives way to upstream's (501772e4).
3. **Proof that nothing was lost:** the compiler's suite against plain 0.0.27; the ports and the library's 24 parts on both back ends; the broken copies; the secrets left in memory and in freed blocks; the speed table.
4. **The toolkit** as one merge, by each file's owner (below).
5. **The app:** `next.sh` turned to 0.0.27, what it refuses mended, then the gate. The pins move last, all at once.

Steps 1 and 3 are this session's, and the way to 0.0.25 took a day and a half. Step 4 is the big one.

## Conflicts in the compiler and std: 37 files

| What of ours | Files | How hard |
|---|---|---|
| `@scrub` | `llvm/llvm_unit`, `llvm/cont` (deleted upstream), `bir/bir`, `bir/types`, `query/stage/body/wire`, `emit/dev/routes`, `emit/inline_opt/rewrite`, `resolve/items_more`, `check/types/traits/impl_ops`, their tests | The hardest. Upstream took out the unused continuation code, so our part in `cont` goes; `fork` became an operation of its own, which `@scrub` and the frame rules must learn |
| the wipe at a trap | `std/rt/mem`, `std/rt/slab_tests`, `llvm/runtime/export_frame`, `llvm/llvm_traps_tests` | Small, but how the thread's own record is laid out and zeroed changed in 0.0.26: our cell there has to be looked at |
| a call that only wipes is kept | `llvm/llvm_rt_views` | Small |
| `@constant_time` | `ir/codes`, `ir/diag`, `diag/render_tests` | Small: numbers of diagnostics |
| listings, static libraries | `drive/cli`, `drive/cli_parse`, `drive/build/targets`, `drive/qv2/artifacts`, `drive_core/link_policy`, `drive_core/toolchain/link_apple`, their tests | Middling: upstream added kinds and pinned archives there too |
| words only | `docs/guide/ffi`, `skills/*`, `drive/guide_data` (now a file under `share/guide`), `bdev/skill/errors` | None |

No conflict does not mean no change: a new operation (`fork`) and new ownership rules can pass `@scrub` or the wipe at a trap by without a word. So the broken copies count for more here than the merge.

## Conflicts in the toolkit: 44 files

| Where | Files in conflict; the worst, by pieces | Whose |
|---|---|---|
| Mac | `metal_mac.m` 27, `shell_mac.m` 15, `smoke_mac.m` 4 | render, with a Mac |
| shared | `step` 19, `a11y` 12, `window/shell` 10, `slab/motion` 8, `slab/field` 7, `gpu/encode` 5, `app/runner` 5, and 16 more | render |
| Linux | `wayland_linux.c` 18, `x11_linux.c` 7, `text_linux.c` 6, three more | Linux |
| Windows | `text_win.c` 5, `shell_win.c` 3, one more | Windows |
| Android | `android.blood` 3, `vulkan_android.c` 3, four more | Android |
| iOS | `ios/surface.blood` 1 | iOS |
| the C interface | `ui_ime.h` 3, `ui_host_abi.h` 4 | render first: all others stand on it |

What went wrong in the last merge, so that it does not again: a line that wipes was lost inside a conflict in `metal_mac.m`, and std's half was forgotten. So: count the wiping lines by kind before and after; look at every conflict's result beside both sides (`git show --remerge-diff`); build each platform with the branch's own std before anything is said to be done.

## What changes for the app

- TLS and cryptography of upstream's packages are asked for by `needs { tls.Tls }`, `{ crypto.Crypto }`. Our own TLS and primitives are not those; what takes `http` or `jwt` has to be looked for.
- Stricter ownership: changed literals, copies of values with inner state. As with 0.0.25, `next.sh` says where.
- In a `Dep`'s root `Grant` a `source:` is wanted. `blood rewrite --to 0.0.27` does part of it.
- Web: an instance is dead after a trap, and is made anew. The demo has to know.

## Which of ours to offer upstream

As issues only, reviewed and posted as before; nothing was posted for this plan. The drafts are in `upstream-issues-0.0.23/` and `upstream-issues-ui/`; each to be tried on 0.0.27 first, for some may be mended there.

1. The wipe at a trap (08), a secret's own text field (`secure-1`), the wipe of a block that grows: what others need as much as we do, and small.
2. `@scrub` (07) and the marks for constant time (09, `qualify.md`): the largest part of what we carry, so the most to gain.
3. A call that only wipes is dropped (02), masks become branches (06): faults, with a program that shows each.
4. The private call that lists folders on iOS (`ios-3`), the processor known at compile time: `vulti/targets` has both, measured on Linux.
5. Static libraries for Windows (10), Android on x86-64, the AES block (17).

Whatever they take leaves the list of what we carry over at each release.
