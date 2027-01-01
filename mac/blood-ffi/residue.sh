#!/bin/sh
# Every search for what the library leaves in memory, on both back ends.
#
#   mac/blood-ffi/residue.sh [folder of the libraries, target/mac-diff]
#
# To run after each change of the library: a leak can show in one build and not
# in another (reports/mac/step4/sessions.md). Needs the case program, and
# <folder>/own and <folder>/clang as differential/run.sh leaves them. Prints counts.
# Fails when a program says no, or when an object that was ended left a copy off the stack.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=${VB_ROOT:-$(cd "$here/../.." && pwd)}
libs=${1:-$root/target/mac-diff} gen=${VB_CASES:-$root/target/mac-cases/release/vb-mac-cases}
"$here/build.sh" --is-fresh "$libs/own" "$libs/clang"
t=$root/target/mac-residue; mkdir -p "$t/key" "$t/ssh"
bad=0
"$gen" 1 1 key | python3 "$here/residue_key.py" "$t/key" > /dev/null
"$gen" 1 1 ssh | python3 "$here/residue_ssh.py" "$t/ssh" > /dev/null
python3 "$here/residue_sessions.py" > "$t/sessions.plan"
python3 "$here/residue_opening.py" > "$t/opening.in"
python3 "$here/residue_short.py" > "$t/short.in"
export MANY=1   # residue_log with 150 logins more: a short text is left behind only where a list grows
python3 "$here/residue_list.py" > "$t/list.in"
python3 "$here/residue_log.py" > "$t/log.in"
python3 "$here/residue_activity.py" > "$t/activity.in"
python3 "$here/residue_quick.py" > "$t/quick.in"
python3 "$here/residue_sharing.py" > "$t/sharing.in"
"$gen" 1 1 pairing | python3 "$here/residue_pairing.py" > "$t/pairing.in"
for g in emergency cosign; do "$gen" 1 1 $g | python3 "$here/residue_inputs.py" $g "$t/$g.in" > /dev/null; done
cc -O2 "$here/residue_read_test.c" -o "$t/read" -lpthread && "$t/read" || { echo "THE SEARCH ITSELF FAILED"; exit 1; }
for v in own clang; do for s in residue residue_key residue_ssh residue_sessions residue_emergency residue_cosign residue_opening residue_pairing residue_quick residue_sharing residue_activity residue_log residue_list residue_short residue_calls; do
    cc -O2 -I"$libs/$v" "$here/$s.c" "$libs/$v/libvulti_blood.a" -o "$t/$s-$v" -lm -lpthread -ldl
    case $s in
        residue|residue_calls) set -- ;;
        residue_key) set -- "$t/key/share.json" "$t/key/patterns" ;;
        residue_ssh) set -- "$t/ssh" ;;
        residue_sessions) set -- "$t/sessions.plan" ;;
        *) set -- "$t/${s#residue_}.in" ;;
    esac
    echo "== $s, $v"
    "$t/$s-$v" "$@" > "$t/$s-$v.out" 2>&1 || { echo "FAILED"; bad=1; }
    [ $s != residue_log ] || MANY=2 "$t/$s-$v" "$@" >> "$t/$s-$v.out" 2>&1 || { echo "FAILED, ended between two parts"; bad=1; }
    cat "$t/$s-$v.out"
    # Where no object is alive any more, nothing may be left; the words are the programs' own.
    case $s in
        residue) words='^  (ended|wiped, not ended|after )' ;;
        residue_key) words='^  (both ended|a damaged blob)' ;;
        residue_ssh) words='^  (the key share ended|SshShare ended|one that does not open|all ended)' ;;
        residue_sessions) words="^(all ended|ended|a reshare's last step refused|a session refused)" ;;
        *) words='^ *all ended' ;;
    esac
    grep -E "$words" "$t/$s-$v.out" | grep -v "after to_save" > "$t/none" || { echo "NO SUCH LINE: $words"; bad=1; }
    if grep -vE "nothing| 0 off the stack, +0 on it" "$t/none"; then echo "LEFT BEHIND"; bad=1; fi
done; done
[ $bad = 0 ] && echo "nothing left behind" || { echo "NOT as expected"; exit 1; }
