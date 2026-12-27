#!/bin/sh
# residue_calls finds what it is there for: each call that wipes a text it was given or writes over its stack, without that.
#   mac/blood-ffi/residue_calls_broken.sh [scratch folder]
set -eu
here=$(cd "$(dirname "$0")" && pwd); t=${1:-$here/../../target/mac-calls-broken}; mkdir -p "$t"; bad=0 n=0
now=; [ "$(uname)" = Darwin ] || now=-Wl,-z,now
while read -r fn file edit; do
    n=$((n + 1))
    [ -n "$edit" ] || edit="/^pub fn vb_mac_$fn(/,/^}/s/^    defer [a-z.]*cover_[a-z]*()\$//"
    ( d=$t/$fn; mkdir -p "$d/cache"; export BLOOD_CACHE_DIR="$d/cache"
      if "$here/build.sh" -o "$d" --edit "$edit" "mac/$file.blood" > "$d/log" 2>&1 \
          && cc -O2 -I"$d" "$here/residue_calls.c" "$d/libvulti_blood.a" -o "$d/calls" $now -lm -lpthread -ldl; then
          "$d/calls" > "$d/out" || true
          if grep "NOT ALLOWED" "$d/out" | grep -q "^  ${fn%_long} "; then echo "caught $fn"; else echo "MISSED $fn"; fi
      else echo "NOT BUILT $fn"; tail -3 "$d/log"; fi > "$t/$fn.said"; rm -rf "${d:?}" ) &
    [ $((n % ${JOBS:-3})) -ne 0 ] || wait
done <<L
new_login imports s/^    defer [a-z.]*cover_[a-z]*()$//;s/vault.text.of_bytes(password)/text(password)/
normalize_vault_name slots s/^    defer [a-z.]*cover_[a-z]*()$//;s/^    std.text.zeroize(mut n)$//
vault_slot_derive_finish slots s/^    defer [a-z.]*cover_[a-z]*()$//;s/^    defer std.text.zeroize(mut [a-z]*)$//
qr_with_vault pairing_calls
qr_with_tailcat pairing_calls
quick_store_get_begin quick_calls s/^    defer [a-z.]*cover_[a-z]*()$//;s/^    defer std.text.zeroize(mut q)$//
quick_store_find_begin quick_calls s/^    defer [a-z.]*cover_[a-z]*()$//;s/^    defer std.text.zeroize(mut q)$//
quick_store_find_with_files_begin quick_calls s/^    defer [a-z.]*cover_[a-z]*()$//;s/^    defer std.text.zeroize(mut q)$//
quick_store_upsert_edit_begin quick_calls s/^    defer [a-z.]*cover_[a-z]*()$//;s/^    defer std.text.zeroize(mut name)$//
totp_from_secret mac s/^    defer [a-z.]*cover_[a-z]*()$//;s/^    std.text.zeroize(mut [ia])$//
activity_event activity s/^    defer [a-z.]*cover_[a-z]*()$//;s/^    defer std.text.zeroize(mut [ksn])$//
passkey_create passkeys s/^                std.*zeroize(mut p.user_[a-z_]*)$//
entry_index_files_in list /^pub fn vb_mac_entry_index_files_in(/,/^}/s/^    defer std.text.zeroize(mut f)$//
setup_session_new sessions s/^    s.context.zeroize()$//
totp_from_secret_long wire s/push_utf8(mut to, b)?;/push_utf8(mut to, b[..b.len() \/ 2])?; std.text.push_utf8(mut to, b[b.len() \/ 2..])?;/
pending_password entries s/let .Some(same) = i.text_is(saved) else { return NONE }/let .Some(p) = i.text() else { return NONE }; let same = std.bytes.eq(std.bytes.of_str(p), saved)/
is_emergency_key emergency /^pub fn vb_mac_is_emergency_key(/,/^}/s/^    defer .*$//
vault_slot_derive_begin slots s/^    defer [a-z.]*cover_[a-z]*()$//;s/^    defer std.text.zeroize(mut [a-z]*)$//
L
wait; cat "$t"/*.said; ! grep -hq "MISSED\|NOT BUILT" "$t"/*.said
