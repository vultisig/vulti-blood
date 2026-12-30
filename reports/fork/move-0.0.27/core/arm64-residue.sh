#!/bin/sh
# COPY of mac/blood-ffi/residue.sh for arm64 under qemu (move to 0.0.27): the compiler is harness-ct/arm64/cc.sh and each program runs under $QEMU;
# inputs are those residue.sh made in target/mac-residue (run it first). Nothing else differs.
# Every search for what the library leaves in memory, on both back ends.
#
#   mac/blood-ffi/residue.sh [folder of the libraries, target/mac-diff]
#
# To run after each change of the library: a leak can show in one build and not
# in another (reports/mac/step4/sessions.md). Needs the case program, and
# <folder>/own and <folder>/clang as differential/run.sh leaves them. Prints counts.
# Fails when a program says no, or when an object that was ended left a copy off the stack.
set -eu
here=$(cd "$(dirname "$0")/../../../../mac/blood-ffi" && pwd); root=${VB_ROOT:-$(cd "$here/../.." && pwd)}
libs=${1:-$root/target/mac-diff} gen=${VB_CASES:-$root/target/mac-cases/release/vb-mac-cases}
t=$root/target/mac-residue; o=${2:?work folder}; mkdir -p "$o"
bad=0; export MANY=1
for v in own clang; do for s in residue residue_key residue_ssh residue_sessions residue_emergency residue_cosign residue_opening residue_pairing residue_quick residue_sharing residue_activity residue_log residue_list residue_short residue_calls; do
    bash "$root/harness-ct/arm64/cc.sh" -O2 -I"$libs/$v" "$here/$s.c" "$libs/$v/libvulti_blood.a" -o "$o/$s-$v" -lm -lpthread -ldl
    case $s in
        residue|residue_calls) set -- ;;
        residue_key) set -- "$t/key/share.json" "$t/key/patterns" ;;
        residue_ssh) set -- "$t/ssh" ;;
        residue_sessions) set -- "$t/sessions.plan" ;;
        *) set -- "$t/${s#residue_}.in" ;;
    esac
    echo "== $s, $v"
    $QEMU "$o/$s-$v" "$@" > "$o/$s-$v.out" 2>&1 || { echo "FAILED"; bad=1; }
    cat "$o/$s-$v.out"
    # Where no object is alive any more, nothing may be left; the words are the programs' own.
    case $s in
        residue) words='^  (ended|wiped, not ended|after )' ;;
        residue_key) words='^  (both ended|a damaged blob)' ;;
        residue_ssh) words='^  (the key share ended|SshShare ended|one that does not open|all ended)' ;;
        residue_sessions) words="^(all ended|ended|a reshare's last step refused|a session refused)" ;;
        *) words='^ *all ended' ;;
    esac
    grep -E "$words" "$o/$s-$v.out" | grep -v "after to_save" > "$o/none" || { echo "NO SUCH LINE: $words"; bad=1; }
    if grep -vE "nothing| 0 off the stack, +0 on it" "$o/none"; then echo "LEFT BEHIND"; bad=1; fi
done; done
[ $bad = 0 ] && echo "nothing left behind" || { echo "NOT as expected"; exit 1; }
