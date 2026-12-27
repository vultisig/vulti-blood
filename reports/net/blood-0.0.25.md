# blood/net on the fork's 0.0.25

2026-12-27, Linux x86-64, compiler of `vulti/all-0.0.25` at f81cf33e, built by `reports/fork/fork-0.0.25/setup.sh fork`. main stays on 0.0.23; nothing here changes it.

**Nothing is refused, and all works.** The stricter borrow checking stops none of blood/net's packages, `xchacha` or `mlkem`.

| Check | 0.0.25 |
|---|---|
| `blood test --release blood/net` in one workspace | 220 of 220, 0 refused |
| the C library, both back ends: servers and clients with Go's library | 45, 2, 3, 20, 4 and 84 of the same lines each; 494 of 494 calls the same as Go's |
| through a proxy; a changed network | 58 of 58 (clang); 10 of 10 (both) |
| `road`, all 17 parts | 123 of 123 |
| size of the library | 6,827,540 bytes, 0.0.23 has 7,080,892 |

Not run on it: speed, constant time and residue, the wider pairs of tcp6 with gVisor, broken copies, a Mac.

**What the move needs here:**

1. **The lock**: `cbor` is pinned to its toolchain's tag. `blood pkg update` once in a workspace gives, for `blood/net/tcaddr/package.lock` and `checks/net/tailcat/package.lock` alike: `ref: "refs/tags/v0.0.25"`, `commit: "427981f4d5a53da52eaa1f70b75170bd23c2de46"`, `hash: "blake3:f4f938d425818d24bf2990fd7db2871bb4a982ec3c3842d299ca4019a380c122"`.
2. **`checks/net/libtailcat/build.sh`** refuses any compiler but 0.0.23: line 26, one pattern. The other scripts take what is on PATH.
3. **Alone, outside a workspace**, a package with a path dependency cannot be judged by `blood check`: that is so on 0.0.23 too. `checks/net/tailcat/stage.sh W`, then `blood check` or `blood test` in W.
