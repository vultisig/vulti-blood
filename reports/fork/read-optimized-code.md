# Reading the optimized code of a port

For finding why a port is slow (missed inlining, bounds checks, copies, no vectorisation).

## With stock 0.0.22 (works now, no fork needed)

```sh
cp -r blood/<port> <scratch>/pk && cd <scratch>/pk
blood build <port> --release --emit cdylib --emit-ir -o ../ir     # IR as Blood hands it to LLVM
sed -n 's/^cflags: //p' ../ir/MANIFEST.txt                        # the flags to use below
clang <those flags> -S ../ir/0022-shard_0.ll -o out.s             # assembly
clang <those flags> -S -emit-llvm ../ir/0022-shard_0.ll -o out.ll # optimized IR
clang <those flags> -c -Rpass-missed=inline -Rpass-missed=loop-vectorize ../ir/0022-shard_0.ll -o /dev/null
```

The port's own functions are in the `shard_<n>` files, std's in the `shard_std_<n>` files.
`--emit-ir` is a hidden option. `llvm-objdump -dr <archive>` always shows the code really shipped.

## With the fork (`vulti/emit-ir`)

Usable. Checked on ML-KEM for linux-x64: 34 units listed, and the 26 distinct objects in the
archive are the ones the listing names. One command writes the IR, the optimized IR and the assembly:

```sh
git -C <blood fork> worktree add <W> origin/vulti/emit-ir; mkdir <O>; cd <W>
export BLOOD_DB=<W>/.blood/store
blood load --stage-only . && blood build --dev blood.drive.main -o <O>/blood-dev      # 3 to 9 min, 6 to 8 GB
BLOOD_CACHE_DIR=<O>/cache BLOOD_DB=<O>/store <O>/blood-dev build --std-store <O>/std-store
unset BLOOD_DB; export BLOOD_CACHE_DIR=<O>/cache BLOOD_STD_STORE=<O>/std-store
export BLOOD_RELEASE_CC=clang                                    # see the warning
cd <copy of the port>
<O>/blood-dev build <port> --release --opt 3 --emit staticlib,ir -o listing           # 18 s for ML-KEM
<O>/blood-dev build <port> --release --opt 3 --emit staticlib -o lib.a
```

`listing/MANIFEST.txt` has a line per unit: `listed: <.s> <.opt.ll> <object name in lib.a>`.

**Warning.** On Linux, Blood compiles releases with its built-in LLVM unless
`BLOOD_RELEASE_CC=clang` is set. Both recipes above show what *clang* makes of the IR (version 18
here), which can differ from the library the harness times. Time the build you read, or confirm the
finding with `llvm-objdump` on the shipped archive.
