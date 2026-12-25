# emit-ir: fork report

## State (2026-12-25, Linux x86-64 run; paused by the coordinator, a few checks not run)

Branch `vulti/emit-ir`, pushed, head `617b7cd`, on top of `dev` 589866c1. The compiler builds with
the installed 0.0.22, the new tests pass, and the listing was compared with real archives of mlkem
(complete) and mldsa (only before the fix below). Nothing is uncommitted.

**On Linux the listing does NOT describe a library built with the defaults.** The listing is always
made by clang. A default Linux release build compiles in process with libLLVM and holds different
code: `vb_mlkem_decaps` is 186 instructions in the default archive and 178 in the listing, and no
object name matches. The way to force clang already exists: `BLOOD_RELEASE_CC=clang` (or a pinned
`BLOOD_CC`). Ship the archive built that way, or the review is of other code. The export now says so
itself (a `note:` line and `listed-note:` in MANIFEST.txt), and so does docs/compiler-workflow.md.

### Commits
- `65c6a8a` WIP: `--emit KIND,ir` and `--emit ir --opt N` (written on the Mac)
- `46cc92a` list the units a release build compiles; say when a build here holds other code
- `cc8a769` SKILL.md text within its 18000-character budget
- `617b7cd` drop unneeded copies in the new tests

### What it does
- `blood build PKG --emit staticlib,ir -o DIR` (or `cdylib,ir`) exports a library package's IR.
  `--emit ir` alone on such a package still fails, now with a hint naming the right form.
- `--opt 0|1|2|3` with an export also writes, per unit, clang's assembly (`.s`) and optimized IR
  (`.opt.ll`), and `listed: <.s> <.opt.ll> <object>` lines in MANIFEST.txt. `<object>` is the member
  name in a clang-built `--emit staticlib` archive (`ar t`). `s` and `z` are refused.

### Bug found by the demo and fixed
As first written, only 14 of 26 archive members matched the manifest even with clang forced. The
export prepared its units by another path than a release build: no trap sites (`file.blood:LINE`), no
type labels, and no move specialization. The first is visible in the objects (extra `.rodata..lsite_*`
sections in the archive). The last could make listed code differ, though no instruction difference
was seen in the two packages. An `--opt` export now takes the build's own steps
(`emit_ir_listed_input` in compiler/emit/emit_ir.blood). The export without `--opt` is unchanged.

### Tests (Linux x86-64)
| What | Result | Sources |
| --- | --- | --- |
| stage-1 build with 0.0.22 | ok | WIP commit |
| stage-2 build (`blood-dev` builds `blood-dev2`) | ok, 519 s; the first try was OOM-killed | 46cc92a |
| `check` of the 5 implementation files | ok | 46cc92a |
| `check` of the 4 test files, emit_ir.blood, artifacts.blood | ok | 617b7cd |
| compiler/emit/emit_ir_tests.blood | 62 passed, 0 failed | 617b7cd |
| compiler/emit/cc_tests.blood | 148 passed, 0 failed | 46cc92a |
| compiler/drive/cli_parse_tests.blood | 80 passed, 0 failed | 46cc92a |
| compiler/drive/build/targets_tests.blood `-k emit-ir` | 5 passed, 0 failed; the first try was OOM-killed | with the 617b7cd edits |
| same file, `-k 'emit-ir --opt lists'` alone | 1 passed, 0 failed | with the 617b7cd edits |
| compiler/drive/skill_drift_tests.blood | 22 passed, **1 failed** | cc8a769 |

`targets_tests.blood` as a whole has no result: it was OOM-killed after 844 s and not repeated.

The drift failure, exactly:

```
blood.drive.skill drift: SKILL.md install snippet aborts safely on failure (depth 0, Direct) native
  fail cases=1: blood trap: assertion_failed in blood:blood.drive.sd_run_install_case#ad37b9cb9a3a780a3a54645087d5388757731db8e8fff23af0693b531bf7c739 at compiler/drive/skill_drift_tests.blood:1496
```

It fails at the same line in the log of the trap-wipe worktree, which has none of these changes, and
this branch does not touch the install snippet. The assertion is that no temporary install directory
is left behind. A guess, not checked: this sandbox puts a refusing `rm` first in PATH. The first
drift run also failed the SKILL.md budget (`18013 > 18000`), which was this branch's fault; `cc8a769`
fixes it.

`blood lint` on the 9 touched files exits 1. Outside the test files, none of its findings with a line
number is on a line this branch added. It gave 11 `needless_clone` advisories on added test lines;
`617b7cd` removes those copies. Two more findings carry no line number and name items this branch did
not add (`reject_repeated_build_flag`, `UnitSourceFilter`). The other findings are on older lines.

### Demo: listing against archive, target `linux-x64`, `--release --opt 3`, clang 18.1.3
Both packages: 26 archive members; 34 listed units, 26 distinct object names.

| Package, function | Compiler | Backend of the archive | Members named in the manifest | Instructions, archive / listing |
| --- | --- | --- | --- | --- |
| mlkem, `vb_mlkem_decaps` | before the fix | default (libLLVM) | 0 of 26 | 186 / 178 |
| mlkem, `vb_mlkem_decaps` | before the fix | `BLOOD_RELEASE_CC=clang` | 14 of 26 | 178 / 178, same text |
| mlkem, `vb_mlkem_decaps` | **with the fix** | `BLOOD_RELEASE_CC=clang` | **26 of 26** | **178 / 178, same text** |
| mldsa, `vd_sign` | before the fix | default (libLLVM) | 0 of 26 | 247 / 220 |
| mldsa, `vd_sign` | before the fix | `BLOOD_RELEASE_CC=clang` | 14 of 26 | 220 / 220, same mnemonics, 4 diff lines in operands |

With the fix, each of the 34 listed mlkem `.s` files was assembled and compared with its archive
member: disassembly and relocations were identical for 34 of 34.

### Not run
- mldsa with the fix, both backends, and mlkem default with the fix (so the `note:` line has been
  seen only through the end-to-end test, not in a demo).
- cc_tests.blood after `617b7cd` (two copies removed in one test; the file passes `check`).
- `blood lint` again after `617b7cd`.
- `check-examples`: called once without its arguments, it printed usage and exited 2.
- targets_tests.blood beyond its 5 `emit-ir` tests.
- Any Apple target with the final code, watchos-arm64 included. The Mac numbers in earlier versions
  of this report came from IR exported before this feature existed.

### Limits
- The listing never uses libLLVM. No `-Os`/`-Oz`, no C sources of a package.
- A program or `cdylib` that links with LTO is optimized again at link; its listing is before that.
- `--json` output has neither the listed count nor the note; MANIFEST.txt has both.

### To finish, in order
Env as in the build section, `$O=/home/user/wt/emit-ir-out`; prefix blood commands with
`/home/user/wt/heavy.sh`. `$O/blood-dev2` and its `$O/std-store2` are built from the final
implementation (`617b7cd` and `cc8a769` changed only tests and SKILL.md).
1. `demo.sh $O/blood-dev2 mldsa linux-x64 vd_sign clang2` with `BLOOD_RELEASE_CC=clang`, then mlkem
   and mldsa without it, all with `BLOOD_STD_STORE=$O/std-store2` and `BLOOD_DB` unset.
2. `$O/blood-dev test -k emit_cc_argv compiler/emit/cc_tests.blood`, then lint on the touched files.
3. On a Mac: the demo for `macos-arm64` and `watchos-arm64`, with `otool` in place of `objdump`.

### Demo script (Linux; `pk/<PKG>` are copies of the packages beside it)

```sh
#!/bin/bash
# usage: demo.sh BLOOD PKG TARGET FUNC TAG  (env picks the backend)
set -u
B=$1; PKG=$2; T=$3; FN=$4; TAG=$5
S=$(cd "$(dirname "$0")" && pwd); OUT=$S/demo/$PKG-$T-$TAG
rm -rf "$OUT"; mkdir -p "$OUT/x"; cd "$S/pk/$PKG" || exit 1
"$B" build "$PKG" --release --opt 3 --emit staticlib --target "$T" -o "$OUT/lib.a" || exit 1
"$B" build "$PKG" --release --opt 3 --emit staticlib,ir --target "$T" -o "$OUT/listing" || exit 1
cd "$OUT"
ar t lib.a | sort > members.txt
sed -n 's/^listed: [^ ]* [^ ]* //p' listing/MANIFEST.txt | sort > listed.txt
echo "== $PKG $T $TAG: members $(wc -l <members.txt), listed units $(wc -l <listed.txt), distinct $(sort -u listed.txt | wc -l)"
echo "in both $(comm -12 <(sort -u members.txt) <(sort -u listed.txt)|wc -l); only archive: $(comm -23 members.txt <(sort -u listed.txt)|wc -l); only listing: $(comm -13 members.txt <(sort -u listed.txt)|wc -l)"
(cd x && ar x ../lib.a)
SF=$(grep -l "^$FN:" listing/*.s | head -1); ST=${SF%.s}
OBJ=$(sed -n "s/^listed: $(basename "$SF") [^ ]* //p" listing/MANIFEST.txt)
echo "$FN listed in $(basename $SF); object $OBJ in archive: $(grep -cxF "$OBJ" members.txt); define in opt IR: $(grep -c "^define .*@$FN(" $ST.opt.ll)"
AO=$(for o in x/*; do nm --defined-only $o 2>/dev/null | grep -q " T $FN\$" && echo $o; done | head -1)
echo "$FN defined in archive member: $AO"
CF=$(sed -n 's/^cflags: //p' listing/MANIFEST.txt); echo "cflags: $CF"
TF=$(tr ' ' '\n' <<<"$CF" | grep -E '^(--target=|-mcpu=|-march=|-mtune=)' | tr '\n' ' ')
dis() { objdump -d --no-show-raw-insn --disassemble="$FN" "$1" | awk -F'\t' '/^ +[0-9a-f]+:/{print $2}' ; }
# reassemble the listing with clang -c, then compare disassembly and section bytes with the member
clang -c $TF -x assembler -o re.o "$SF" || echo "reassemble failed"
dis "$AO" | sed 's/ *$//' > a.ins; dis re.o | sed 's/ *$//' > l.ins
awk '{print $1}' a.ins > a.mn; awk '{print $1}' l.ins > l.mn
awk -v f="$FN:" '$1==f{on=1;next} on&&/^\.Lfunc_end/{exit} on&&/^\t[a-z]/{print $1}' "$SF" > s.mn
echo "$FN instructions: archive $(wc -l <a.mn), listing .s text $(wc -l <s.mn), listing assembled $(wc -l <l.mn); mnemonic diff lines $(diff a.mn l.mn|wc -l); full-text diff lines $(diff a.ins l.ins|wc -l)"
# every matched member: .text* bytes of archive object vs reassembled listing
same=0; diffn=0; tot=0
while read -r _ sfile _ obj; do
  [ -f "x/$obj" ] || continue; tot=$((tot+1))
  clang -c $TF -x assembler -o re2.o listing/$sfile 2>/dev/null
  h() { objdump -d -r --no-show-raw-insn "$1" | tail -n +4 | cksum; }
  if [ "$(h x/$obj)" = "$(h re2.o)" ]; then same=$((same+1)); else diffn=$((diffn+1)); echo "  differs: $sfile $obj"; fi
done < <(grep '^listed: ' listing/MANIFEST.txt)
echo "matched members with identical disassembly+relocations to the reassembled listing: $same of $tot (differ $diffn)"
```

### Draft upstream issue (a draft; not filed)
Title: `build --emit ir` cannot export a library package, and there is no way to read the optimized code of a static library

`blood build PKG --emit ir -o DIR` on a package of `@export` functions fails with "expected
exactly one build entry: PKG". `--emit` takes one value, so `ir` implies an executable. The driver
already supports a library export (`Command.Build { kind: .CDylib, emit_ir: true }`), reachable only
through the hidden `--emit-ir`. Separately, the export is IR from before optimization and refuses
`--opt`, so someone reviewing branch-free code must disassemble the archive.

Proposal (implemented on a branch): `--emit KIND,ir`; and `--emit ir --opt 0..3` also writes, per
unit, the assembly and optimized IR that clang produces under the release flags of that kind (LTO and
PGO off). `listed:` manifest lines name the object a clang build gives the same unit, so a listing can
be matched to `ar t` of the archive. For this, an `--opt` export prepares its units as a release build
does (move specialization, trap sites, type labels); the plain export does not.

Limits: the listing uses clang only. Where libLLVM compiles release builds in process (the Linux
default) the archive holds other code, so the export prints a note and points to
`BLOOD_RELEASE_CC=clang`. No `-Os`/`-Oz`, no package C sources, and code is shown before LTO.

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
