# emit-ir: fork report

## HANDOFF (work in progress)

State in one line: the feature is written and committed as WIP on branch `vulti/emit-ir`
(commit 65c6a8ae, on top of `dev` 589866c1, in the fork of the Blood compiler; not pushed), but
it has NOT been compiled as a whole and none of its new tests has run. The demonstration on
mlkem/mldsa has not been done with the new code.

### What the change is
- Cause of the refusal: `blood build mlkem --emit ir` fails with "expected exactly one build
  entry: mlkem" because `--emit` takes ONE value, so `ir` forces the executable kind and a package
  of `@export` functions has no entry. The compiler already exports a library's IR when the
  command carries a library kind and `emit_ir` (hidden spelling that works on 0.0.22 and dev:
  `blood build mlkem --emit cdylib --emit-ir -o DIR`, or `--emit-ir --staticlib`; verified, 34
  shards). The bug is only that the documented `--emit` cannot say both.
- Fix (compiler/drive/cli_parse.blood): `--emit` accepts one link kind, `ir`, or both:
  `--emit staticlib,ir` / `cdylib,ir`. The refusal for a kind-less export now adds a hint
  (compiler/drive/qv2/artifacts.blood).
- New: `--emit ir --opt 0|1|2|3` (was refused) also has clang write, per unit, `NNNN-<unit>.s`
  and `NNNN-<unit>.opt.ll` beside `NNNN-<unit>.ll`, under the flags a Release build of that kind
  uses with clang (LTO and PGO forced off), and adds `listed: <.s> <.opt.ll> <object name>` lines
  to MANIFEST.txt. The object name is the content key the real build gives that unit's object,
  which is the member name inside a `--emit staticlib` archive (`ar t`): same name = same IR
  bytes + same clang + same flags. `--opt s|z` is refused for exports. Code:
  compiler/emit/emit_ir.blood (`emit_cc_digest_listed`, `emit_ir_listed_manifest`,
  `emit_ir_list_units`, `emit_ir_unit_order`), compiler/emit/cc/stage.blood (`CcOutput`,
  `emit_cc_argv_as`), compiler/drive/cli.blood (report text "(N listed)").
- Docs changed in the same commit: docs/compiler-workflow.md, docs/guide/ffi.md,
  skills/blood/SKILL.md, `--help` text in VERB_SPECS.

### Finished and measured (before the change, by hand)
- Bootstrap recipe below: works, timings real.
- Feasibility of the design, by hand with the UNMODIFIED dev compiler on a copy of
  vulti-blood/blood/mlkem, macos-arm64: exported IR with `--emit-ir --staticlib`, compiled
  `0022-shard_0.ll` with the MANIFEST cflags and `clang -S`; `_vb_mlkem_decaps` has 179
  instructions in that assembly and 179 in `otool -tV` of the archive member, mnemonic sequence
  identical (diff empty). Not yet checked: that the manifest object names equal the archive
  member names (the real build attaches source/blame data the export does not; if the IR bytes
  differ the names will differ and the `listed:` object column must be dropped or the export
  must be fed the same sources). Not checked at all: mldsa, watchos-arm64.
- On this Mac release objects are compiled by Apple clang (no Homebrew `llvm`/`llvm@23`
  libLLVM is found); on Linux the default is in-process libLLVM, which the listing does not use.

### Written but untested
- All code above. One `blood check` of the five non-test files (3 min 12 s) reported exactly one
  error (a borrowed `for` element stored in an error value, cli_parse.blood); fixed by
  `.clone()`, not re-checked. A stage-2 compiler build (`blood-dev build --dev blood.drive.main`, started BEFORE that fix)
  was killed for the handoff after 4 min 33 s; it had printed no diagnostics and produced no binary,
  so it proves nothing either way.
- New tests, never run: compiler/drive/cli_parse_tests.blood (list parsing, `--opt` with
  export, s/z refusal, help text), compiler/emit/cc_tests.blood (`emit_cc_argv_as`),
  compiler/emit/emit_ir_tests.blood (3 tests: unit order + stale-file cleanup + manifest lines;
  mock-clang argv; listed identity), compiler/drive/build/targets_tests.blood (end to end on a
  two-export library, including "archive member name is in the manifest").
  Likely first failures: Blood syntax slips in the tests (e.g. `for x in [..]` over literals,
  tuple destructuring from `try`, `std.sys.Fs.read`/`list` return types, `host.triple()`).

### Not started
- `blood lint` on touched files; `compiler/drive/skill_drift_tests.blood`; `blood-dev check-examples`.
- Demonstration on mlkem and mldsa for macos-arm64 and watchos-arm64 (script below).
- Listing through libLLVM (Linux default backend), `-Os/-Oz`, package C sources, post-LTO code.
- Upstream issue text (draft at the end of this file is a first version).

### Next steps, in order
1. Build and check (see recipe; `$O/blood-dev` is the stage-1 compiler):
   `$O/blood-dev check compiler/emit/emit_ir.blood compiler/emit/cc/stage.blood compiler/drive/cli_parse.blood compiler/drive/qv2/artifacts.blood compiler/drive/cli.blood`
2. Tests:
   `$O/blood-dev test compiler/emit/emit_ir_tests.blood` (56 `emit_ir` tests passed before the change)
   `$O/blood-dev test -k 'emit_cc_argv' compiler/emit/cc_tests.blood` (or the whole file)
   `$O/blood-dev test -k 'build --emit' compiler/drive/cli_parse_tests.blood` and `-k 'lto, --pgo'`
   `$O/blood-dev test -k 'emit-ir' compiler/drive/build/targets_tests.blood`
   `$O/blood-dev test compiler/drive/skill_drift_tests.blood`
3. `$O/blood-dev build --dev blood.drive.main -o $O/blood-dev2`, then a std-store for it, then
   the demo script for `mlkem vb_mlkem_decaps` and `mldsa <an exported vb_ function>` with
   targets `macos-arm64` and `watchos-arm64`.
4. `blood lint` on the touched files; split the WIP commit if wanted; finish this report.

### Demo script (was scratch `demo.sh`; expects `pk/<PKG>` copies beside it; BLOOD_CACHE_DIR and BLOOD_STD_STORE exported, BLOOD_DB unset)

```sh
#!/bin/sh
# usage: demo.sh BLOOD PKG TARGET FUNC   (run from scratch dir holding pk/PKG)
# Lists PKG at -O3 and compares the listing with the static archive built the same way.
set -eu
B=$1; PKG=$2; T=$3; FN=$4
S=$(cd "$(dirname "$0")" && pwd)
OUT=$S/demo/$PKG-$T
rm -rf "$OUT"; mkdir -p "$OUT"
cd "$S/pk/$PKG"
"$B" build "$PKG" --release --opt 3 --emit staticlib --target "$T" -o "$OUT/lib.a"
"$B" build "$PKG" --release --opt 3 --emit staticlib,ir --target "$T" -o "$OUT/listing"
cd "$OUT"
# 1. archive members vs manifest object names
ar t lib.a | grep '\.o$' | sort > members.txt
sed -n 's/^listed: [^ ]* [^ ]* //p' listing/MANIFEST.txt | sort -u > listed-objs.txt
echo "archive members: $(wc -l < members.txt | tr -d ' ')   listed units: $(grep -c '^listed: ' listing/MANIFEST.txt)   distinct listed objects: $(wc -l < listed-objs.txt | tr -d ' ')"
echo "members not in listing: $(comm -23 members.txt listed-objs.txt | wc -l | tr -d ' ')   listed objects not in archive: $(comm -13 members.txt listed-objs.txt | wc -l | tr -d ' ')"
# 2. defined function symbols: archive vs listing .s
mkdir -p x && (cd x && ar x ../lib.a)
nm -U x/*.o 2>/dev/null | awk '$2 ~ /^[Tt]$/ {print $3}' | sort -u > syms-archive.txt
grep -h -E '^[_A-Za-z$."][^ ]*:' listing/*.s | grep -v -E '^(L|l_|ltmp)' | sed 's/:.*//; s/^"//; s/"$//' | sort -u > labels-listing.txt
comm -23 syms-archive.txt labels-listing.txt > syms-missing.txt
echo "text symbols in archive: $(wc -l < syms-archive.txt | tr -d ' ')   of them absent from listing .s: $(wc -l < syms-missing.txt | tr -d ' ')"
# 3. one function: IR present, mnemonics equal
SFILE=$(grep -l "^_$FN:" listing/*.s | head -1)
OPT=${SFILE%.s}.opt.ll
echo "function $FN: asm in $(basename "$SFILE"), define in opt IR: $(grep -c "^define .*@$FN(" "$OPT")"
OBJ=$(sed -n "s/^listed: $(basename "$SFILE") [^ ]* //p" listing/MANIFEST.txt)
echo "its object per manifest: $OBJ   in archive: $(grep -c "^$OBJ$" members.txt)"
otool -tV -p "_$FN" "x/$OBJ" | awk -v f="_$FN:" 'NR>1 { if ($1 ~ /:$/) { if ($1 != f) exit; next } print $2 }' | grep -v '^$' > dis.mn
awk -v f="_$FN:" '$1==f{on=1;next} on&&/^[_A-Za-z"][^ \t]*:/{exit} on&&/^\t[a-z]/{print $1}' "$SFILE" > asm.mn
echo "instructions: archive $(wc -l < dis.mn | tr -d ' ')   listing $(wc -l < asm.mn | tr -d ' ')   mnemonic diff lines: $(diff dis.mn asm.mn | wc -l | tr -d ' ')"
# 4. strongest check: assemble the listing and compare section bytes
clang -c $(sed -n 's/^cflags: //p' listing/MANIFEST.txt | tr ' ' '\n' | grep -E '^(--target=|-mcpu=|-isysroot)' | tr '\n' ' ') -o reasm.o "$SFILE" 2>/dev/null || { echo "reassemble failed"; exit 0; }
otool -t "x/$OBJ" | tail -n +2 | cksum > a.sum; otool -t reasm.o | tail -n +2 | cksum > b.sum
echo "__text of archive member vs reassembled listing: $(cmp -s a.sum b.sum && echo identical || echo differ)"
```

### Draft upstream issue
Title: `build --emit ir` cannot export a library package, and there is no way to read the optimized code of a static library

`blood build PKG --emit ir -o DIR` on a package of `@export` functions fails with "expected
exactly one build entry: PKG". `--emit` takes one value, so `ir` implies an executable; the
driver already supports a library export (`Command.Build { kind: .CDylib, emit_ir: true }`,
reachable only through the hidden `--emit-ir`). Separately, the export is pre-optimization IR
and refuses `--opt`, so someone reviewing branch-free code must disassemble the archive.
Proposal (implemented on a branch): `--emit KIND,ir`; and `--emit ir --opt 0..3` additionally
writes per unit the assembly and optimized IR that clang produces under the release flags of
that kind (LTO/PGO off), with `listed:` manifest lines naming the object key the build gives
the same unit, so a listing can be matched to `ar t` of the archive. Limits: clang backend
only (not in-process libLLVM), no `-Os/-Oz`, no package C sources, per-unit code before LTO.

---


## How to build the compiler from a worktree (works, measured 2026-12-25)

Machine: Apple silicon, 18 cores, 128 GB, macOS 25.6 (Darwin), Apple clang 21, heavily loaded
(load average 60-160: four agents bootstrapping at once). Installed compiler: `blood 0.0.22`
(`~/.blood/bin/blood`), which is the seed pinned in `.github/release/seed.json` — it builds
`dev` (589866c1) directly, no reset to `v0.0.22` is needed.

`W` = your worktree, `O` = `<worktree>-out` (outside the checkout).

```sh
W=/Users/dev/Dev/Vulti/blood-fork-wt/<name>; O=/Users/dev/Dev/Vulti/blood-fork-wt/<name>-out
mkdir -p $O; cd $W

# 1. Stage 1: build the worktree's compiler with the installed 0.0.22.
#    0.0.22 keeps its store in the checkout (.blood/, git-ignored); pin it with BLOOD_DB.
export BLOOD_DB=$W/.blood/store
~/.blood/bin/blood load --stage-only .                         # 8 s
~/.blood/bin/blood build --dev blood.drive.main -o $O/blood-dev  # 2 min 07 s wall (350 s CPU), 107 MB binary, store 3.0 GB
$O/blood-dev --version                                         # blood 0.0.22 (#8dc8f495, ...) - the hash differs from the installed one

# 2. From here on use ONLY $O/blood-dev. The dev compiler (0.0.23-to-be) keeps its cache OUTSIDE
#    the checkout (default ~/.cache/blood); keep it private to you with these two (BLOOD_CACHE_DIR
#    must be absolute and outside the checkout, so it cannot live in the worktree itself):
export BLOOD_CACHE_DIR=$O/cache BLOOD_DB=$O/store
$O/blood-dev load --stage-only .                               # 30 s first time
$O/blood-dev test -k 'emit_ir' compiler/emit/emit_ir_tests.blood   # 25 s cold: "ok ... passed=56 failed=0"
```

Notes
- No network is touched by any of this.
- Always run `blood` with the worktree as cwd (`cd $W`); `blood build` prints nothing until done.
- `--dev` = unoptimized compiler; fine for tests. After editing compiler sources, rebuild with
  `$O/blood-dev build --dev blood.drive.main -o $O/blood-dev2` (timing added below when measured).
- Inner loop without rebuilding the binary: `$O/blood-dev test -k NAME path/to/x_tests.blood`
  runs the tests of the edited sources directly (auto-syncs your edits).
- `blood check` of five compiler files, cold, took 3 min 12 s wall under load (it checks the
  whole closure once; later runs are incremental). `blood test` of one file: 25 s.
- To compile an OUTSIDE package (e.g. a copy of vulti-blood/blood/mlkem) the bare binary has no
  `std`: build a std-store for it once (51 s), and do NOT export BLOOD_DB there (it is bound to
  the compiler worktree and makes `blood` resolve names in the wrong checkout):

  ```sh
  cd $W && BLOOD_CACHE_DIR=$O/cache BLOOD_DB=$O/store $O/blood-dev build --std-store $O/std-store   # 51 s
  cd /path/to/copy/of/mlkem && rm -rf .blood
  env -u BLOOD_DB BLOOD_CACHE_DIR=$O/cache BLOOD_STD_STORE=$O/std-store \
      $O/blood-dev build mlkem --release --emit staticlib --target macos-arm64 -o x.a             # 6 s
  ```
  A std-store is sealed to one exact compiler binary: after you rebuild the compiler to a new
  file (`blood-dev2`), build a new std-store with that binary.

(rest of the report follows when the feature is done)
