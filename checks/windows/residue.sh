#!/bin/bash
# residue.sh OUT      mac/blood-ffi/residue.sh for windows-x64, under Wine: what the core leaves of a secret in memory, off the stack and on it. The
# programs are that folder's own, each changed by `sed` in three words and given win_posix.h; so is the rule by which they pass: where no object lives any
# more nothing may be left. OUT: core.sh build's folder. GEN, WIN: as core.sh.
set -eu; here=$(cd "$(dirname "$0")" && pwd) ffi=$(cd "$(dirname "$0")/../../mac/blood-ffi" && pwd); out=$(realpath "$1") W=${WIN:-/opt/win}; CC=$here/../../windows/pkg/toolchain/cc.sh
t=$out/residue; mkdir -p "$t/key" "$t/ssh"; export MANY=1; export here ffi out W CC t
"$GEN" 1 1 key | python3 "$ffi/residue_key.py" "$t/key" > /dev/null; "$GEN" 1 1 ssh | python3 "$ffi/residue_ssh.py" "$t/ssh" > /dev/null
python3 "$ffi/residue_sessions.py" > "$t/sessions.plan"; for s in opening short list log activity quick sharing; do python3 "$ffi/residue_$s.py" > "$t/$s.in"; done
"$GEN" 1 1 pairing | python3 "$ffi/residue_pairing.py" > "$t/pairing.in"; for g in emergency cosign; do "$GEN" 1 1 $g | python3 "$ffi/residue_inputs.py" $g "$t/$g.in" > /dev/null; done
# `unsigned long` has 32 bits on Windows: an address does not fit. In the programs and in what they share.
words='s/#include <pthread.h>//; s/unsigned long/unsigned long long/g; s/%lx-%lx/%llx-%llx/; s/\(int main(.*) {\)/\1 _setmode(1, _O_BINARY);/; s/^    for (int op = 0; op < (int)OPS; op++) for/    for (int op = 0; op < (int)OPS; op++) if (mine(op, FN[op].name)) for/'; export words
sed "$words" "$ffi/residue_look.h" > "$t/residue_look.h"
"$CC" --target=x86_64-pc-windows-msvc -O2 -c -o "$t/posix.obj" "$here/../../windows/ui_shell/c/posix.c"
one() { s=$1; cd "$t"
    { echo '#include "win_posix.h"'; sed "$words" "$ffi/$s.c"; } > "$s.c"
    # A program that stands in for the random bytes does so for Blood's std on Windows too.
    own=; ! grep -qE 'int getentropy\(|residue_look.h' "$s.c" || own=1
    [ -z "$own" ] || echo 'LONG __stdcall BCryptGenRandom(void *g, uint8_t *to, ULONG n, ULONG w) { (void)g; (void)w; return getentropy(to, n); }' >> "$s.c"
    "$CC" --target=x86_64-pc-windows-msvc -O2 -fms-runtime-lib=dll -Wno-everything -I"$here" -I"$out" -I"$ffi" -c -o "$s.obj" "$s.c" || { echo "== $s: NOT BUILT"; return; }
    x=; [ -n "$own" ] || x="posix.obj -lbcryptprimitives"
    "$CC" --target=x86_64-pc-windows-msvc -fms-runtime-lib=dll -fuse-ld=lld -Wl,/NODEFAULTLIB:libcmt -Wl,/STACK:8388608 "$s.obj" $x "$out/hypotf.obj" "$out/libvulti_blood.a" -o "$s.exe" -lkernel32 -lsynchronization -lbcrypt -lws2_32 -llegacy_stdio_definitions -lmsvcrt -lucrt -lvcruntime || { echo "== $s: NOT LINKED"; return; }
    case $s in residue|residue_calls) a=() ;; residue_key) a=(key/share.json key/patterns) ;; residue_ssh) a=(ssh) ;; residue_sessions) a=(sessions.plan) ;; *) a=("${s#residue_}.in") ;; esac
    r=0; if [ $s = residue_calls ] && [ -z "${CALL:-}" ]; then   # in four parts, side by side
        for i in 0 1 2 3; do WENV="PART=$i" timeout ${MOST:-3000} "$W/wine.sh" "$s.exe" > "$s.out$i" 2>&1 & w="${w:-} $!"; done; for i in $w; do wait $i || r=$?; done; cat "$s".out[0-3] > "$s.out"
    else WENV="MANY=1 ${CALL:+CALL=$CALL} ${REGISTERS:+REGISTERS=1}" timeout ${MOST:-600} "$W/wine.sh" "$s.exe" "${a[@]}" > "$s.out" 2>&1 || r=$?; fi
    case $s in residue) w='^  (ended|wiped, not ended|after )' ;; residue_key) w='^  (both ended|a damaged blob)' ;; residue_ssh) w='^  (the key share ended|SshShare ended|one that does not open|all ended)' ;;
        residue_sessions) w="^(all ended|ended|a reshare's last step refused|a session refused)" ;; *) w='^ *all ended' ;; esac
    grep -E "$w" "$s.out" | grep -v "after to_save" > "$s.none" || true; n=$(wc -l < "$s.none"); left=$(grep -vcE "nothing| 0 off the stack, +0 on it" "$s.none" || true)
    if [ $r = 0 ] && [ "$n" -gt 0 ] && [ "$left" = 0 ]; then echo "ok   $s: $n places looked at after the end, nothing left"; else echo "FAIL $s: exit $r, $n places, $left with something left"; fi; }
export -f one; for s in ${ONLY:-residue residue_key residue_ssh residue_sessions residue_emergency residue_cosign residue_opening residue_pairing residue_quick residue_sharing residue_activity residue_log residue_list residue_short residue_calls}; do echo $s; done | xargs -P 3 -I{} bash -c 'one {}'
