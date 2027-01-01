#!/bin/sh
# residue_calls finds what it is there for: each call that wipes a text it was given or writes over its stack, without that.
#   mac/blood-ffi/residue_calls_broken.sh [scratch folder]
set -eu
here=$(cd "$(dirname "$0")" && pwd); t=${1:-$here/../../target/mac-calls-broken}; mkdir -p "$t"; bad=0 n=0
# Outside the checkout: Blood 0.0.27 takes no cache inside one.
c=$(mktemp -d); trap 'rm -rf "$c"' EXIT
# `left`: the call has a copy on its stack, whatever the compiler makes of the rest: its own may lie in a freed block alone, where its text, no secret, may be.
# The copy is at the low end of a large array: near the call's top the search writes over it before it looks.
left='s/^\(fn NAME_(\([a-z_]*\): \[u8\], mut out: \[u8\]) -> i32 {\) \(.*\) }$/\1 let left: [u8; 16384] = [0; 16384]; let _ = std.slice.copy_bytes(mut left, \2[..std.num.min(\2.len(), 64)]); let at: u64 = 7; let _ = left[at.black_box() % 16384].black_box(); \3 }/'
while read -r fn file edit; do
    n=$((n + 1))
    [ "$edit" != left ] || edit="/^pub fn vb_mac_$fn(/,/^}/s/^    defer [a-z.]*cover_[a-z]*()\$//;$(printf '%s' "$left" | sed "s/NAME/$fn/")"
    [ -n "$edit" ] || edit="/^pub fn vb_mac_$fn(/,/^}/s/^    defer [a-z.]*cover_[a-z]*()\$//"
    ( d=$t/$fn; mkdir -p "$d" "$c/$fn"; export BLOOD_CACHE_DIR="$c/$fn"
      if "$here/build.sh" -o "$d" --edit "$edit" "mac/$file.blood" > "$d/log" 2>&1 \
          && cc -O2 -I"$d" "$here/residue_calls.c" "$d/libvulti_blood.a" -o "$d/calls" -lm -lpthread -ldl; then
          "$d/calls" > "$d/out" || true
          if grep "NOT ALLOWED" "$d/out" | grep -q "^  $fn "; then echo "caught $fn"; else echo "MISSED $fn"; fi
      else echo "NOT BUILT $fn"; tail -3 "$d/log"; fi > "$t/$fn.said"; rm -rf "${d:?}" "${c:?}/$fn" ) &
    [ $((n % ${JOBS:-3})) -ne 0 ] || wait
done <<L
new_login imports s/^    defer [a-z.]*cover_[a-z]*()$//;s/vault.text.of_bytes(password)/text(password)/
normalize_vault_name slots s/^    defer [a-z.]*cover_[a-z]*()$//;s/^    std.text.zeroize(mut n)$//
vault_slot_derive_finish slots s/^    defer [a-z.]*cover_[a-z]*()$//;s/^    defer std.text.zeroize(mut [a-z]*)$//
qr_with_vault pairing_calls
qr_with_tailcat pairing_calls
quick_store_get_begin quick_calls s/^    defer [a-z.]*cover_[a-z]*()$//;s/^    defer std.text.zeroize(mut q)$//
quick_store_find_begin quick_calls left
quick_store_find_with_files_begin quick_calls left
quick_store_passkeys_begin quick_calls left
quick_store_upsert_edit_begin quick_calls
totp_from_secret mac s/^    defer [a-z.]*cover_[a-z]*()$//;s/^    std.text.zeroize(mut [ia])$//
activity_event activity
pending_password entries s/let .Some(same) = i.text_is(saved) else { return NONE }/let .Some(p) = i.text() else { return NONE }; let same = std.bytes.eq(std.bytes.of_str(p), saved)/
is_emergency_key emergency /^pub fn vb_mac_is_emergency_key(/,/^}/s/^    defer .*$//
vault_slot_derive_begin slots s/^    defer [a-z.]*cover_[a-z]*()$//;s/^    defer std.text.zeroize(mut [a-z]*)$//
L
wait; cat "$t"/*.said; ! grep -hq "MISSED\|NOT BUILT" "$t"/*.said
