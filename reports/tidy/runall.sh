#!/bin/bash
# runall.sh <label> <prefix>   prefix: "harness-" before the move, "harness/" after
# Builds every Blood module, then every harness's own build script and cargo test.
. /opt/vt/env.sh
label=$1; pre=$2
# the long differential runs at 5 percent of their cases, the same before and after
export VA_PERCENT=${PCT:-5} VCO_PERCENT=${PCT:-5} VE_PERCENT=${PCT:-5} VK3_PERCENT=${PCT:-5} VPK_PERCENT=${PCT:-5} VPR_PERCENT=${PCT:-5} VP_PERCENT=${PCT:-5} VQ_PERCENT=${PCT:-5} VR_PERCENT=${PCT:-5} VS3_PERCENT=${PCT:-5} VSH_PERCENT=${PCT:-5} VS_PERCENT=${PCT:-5} VUN_PERCENT=${PCT:-5} VV_PERCENT=${PCT:-5} VY_PERCENT=${PCT:-5}
root=/home/user/vulti-blood
out=$SCRATCH/run-$label
mkdir -p "$out"
cd "$root"
if [ -z "${SKIP_BLOOD:-}" ]; then
# 0. the crates, and the Rust side of the reverse seam (blood/*/crypto link it)
( timeout 3600 cargo fetch --locked >"$out/fetch.log" 2>&1; echo "fetch rc=$?"; timeout 3600 crypto-seam/build.sh >"$out/crypto-seam.log" 2>&1; echo "crypto-seam rc=$?" ) >>"$out/blood.summary"
# 1. Blood modules behind the workspace harnesses
for d in blood/*/package.blood; do m=$(basename $(dirname $d))
  ( timeout 900 scripts/build-blood.sh $m >"$out/blood-$m.log" 2>&1; echo "blood $m rc=$?" ) >>"$out/blood.summary"
done
fi
# 2. harness dirs
if [ "$pre" = "harness-" ]; then dirs="harness $(ls -d harness-*)"; else dirs=$(ls -d harness/*/); fi
for d in $dirs; do d=${d%/}
  name=${d#harness-}; name=${name#harness/}; [ "$d" = harness ] && name=usage
  log="$out/h-$name.log"; : >"$log"
  [ -f "$d/Cargo.toml" ] || { echo "$name NOCARGO" >>"$out/summary"; continue; }
  case " ${SKIP:-} " in *" $name "*) echo "$name | skipped (too slow in debug) | -" >>"$out/summary"; continue;; esac
  if grep -q '^\[workspace\]' "$d/Cargo.toml"; then
    if [ -f "$d/build-blood.sh" ]; then ( timeout 1800 "$d/build-blood.sh" >>"$log" 2>&1; echo "build-blood rc=$?" >>"$log" ); fi
    ( cd "$d" && timeout 3600 cargo test --no-fail-fast --locked >>"$log" 2>&1; echo "cargo-test rc=$?" >>"$log" )
  else
    pkg=$(sed -n 's/^name = "\(.*\)"/\1/p' "$d/Cargo.toml" | head -1)
    ( timeout 3600 cargo test -p "$pkg" --no-fail-fast --locked >>"$log" 2>&1; echo "cargo-test rc=$?" >>"$log" )
  fi
  p=$(grep -E '^test result' "$log" | sed -E 's/.* ([0-9]+) passed; ([0-9]+) failed; ([0-9]+) ignored.*/\1 \2 \3/' | awk '{p+=$1;f+=$2;i+=$3} END{print p+0, f+0, i+0}')
  echo "$name | $(grep -E '^(build-blood|cargo-test) rc=' "$log" | tr '\n' ' ')| passed/failed/ignored $p" >>"$out/summary"
  grep -E '^test .* \.\.\. ' "$log" | sed -E 's/ \.\.\. (ok|FAILED|ignored).*/ \1/' | sort >"$out/tests-$name.txt"
done
echo DONE >>"$out/summary"
