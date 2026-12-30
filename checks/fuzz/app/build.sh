#!/bin/sh
# Builds the fuzzer of the app's own readers: checks/fuzz/app/build.sh [--asan] -> target/fuzz/app or app-asan. After ../build.sh, whose copy of the core it takes.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); out=${FZ_OUT:-$root/target/fuzz}; name=app san=
[ "${1:-}" != --asan ] || { name=app-asan; san=address,; }
export PATH="$PATH:$HOME/.blood/bin" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CC="$here/../fzclang" BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR:-$HOME/.cache/vb-fuzz-app}
ui=$root/blood/ui_app p=$out/app-stage/vulti_mac; rm -rf "${out:?}/app-stage"; mkdir -p "$out/app-stage"
cp -r "$root/target/fuzz/core-lib/src/vulti_mac" "$p"; rm -rf "$p/.blood"; mkdir "$p/app"
python3 "$ui/direct.py" "$p/mac"
cp "$here/fuzz.blood" "$here/stand-ins.blood" "$ui/core/call.blood" "$ui/core/given_back.blood" "$p/app/"
# Without the one function that wants the app's translations.
awk '/^\/\/\/ The open vault.s cards/ { next } /^pub fn cards_of\(/ { off = 1 } !off { print } off && /^}/ { off = 0 }' "$ui/screens/d_browser.blood" > "$p/app/d_browser.blood"
{ cat "$here/code.blood"; echo; for f in code_now field_of; do awk -v f="$f" 'index($0, "pub fn " f "(") == 1 { on = 1 } on { print } on && /}$/ && (/^}/ || /^pub fn.*}$/) { exit }' "$ui/state.blood"; done; } > "$p/app/code.blood"
# The app's messages, the names of its files, a slot's text once it is open, the public head of a backup: their own text, without what wants the rest of the app.
part() { awk -v from="$2" 'index($0, from) == 1 { on = 1 } on { print } on && (/^}/ || /^[^ ].*}$/ || /;$/) { exit }' "$ui/$1"; echo; }
{ echo "namespace app.link"; awk '/^\/\/ -+ messages/ { on = 1 } /^\/\/ [-]+ nothing/ { on = 0 } on' "$ui/core/link.blood"; } > "$p/app/link.blood"
P=core/places.blood; { echo "namespace app.places"; grep -E 'pub enum Side|^const IN_GROUP|^pub const (BESIDE|AMONG|AFTER)' "$ui/$P"; part $P "pub fn of("; } > "$p/app/places.blood"
T=core/stored.blood; { echo "namespace app.stored"; echo "struct Stored { device: u8 = 0, roster: Vec<(u8, Vec<u8>)> = [], names: Vec<(u8, str)> = [], recent: std.Map<str, u64>, others: Vec<(str, str)> = [], key_unchecked: Option<u32> = .None, spare_unchecked: Option<u32> = .None }"
  for f in "fn un64(" "fn bad(" "fn text_at(" "fn bytes_at(" "fn number_at(" "fn read_roster(" "pub fn of_a_save("; do part $T "$f"; done
  # `load_from` as far as it reads the text: what the core opens of it (share, vault, log) is target `slot` of the core.
  echo "pub fn read_slot(plain: [u8]) -> Stored fails { app.call.Fault } {"; part $T "fn load_from(" | sed -n '/let .Some(d) = /,$p' | sed 's/Stored.empty()/Stored { recent: std.Map.new() }/; /errdefer s.end()/d; /s\.share = /d; /s\.device = /d; /s\.vault = /d; /defer share/d; /on_disk = /d; /s\.name = /d; /s\.slot = /d; s/^    if log {/    if true {/; /s\.log = /d; s/let share = bytes_at/let _ = bytes_at/; s/let v = bytes_at/let _ = bytes_at/; s/let l = bytes_at/let _ = bytes_at/'; } > "$p/app/stored.blood"
B=core/backup.blood; { echo "namespace app.backup"; echo 'fn other(why: str) -> app.call.Fault { app.call.Fault { tag: app.call.OTHER, why: why.clone() } }'; grep -E '^(pub )?const NOT_BACKUP' "$ui/$B"; for f in "fn head_length(" "fn public_header(" "pub fn pairing_key(" "pub fn identifier(" "pub fn belongs("; do part $B "$f"; done; } > "$p/app/backup.blood"
cp "$ui/core/note_text.blood" "$p/app/"
{ echo "namespace app.adding"; grep -E '^pub const (RESTORE_PREFIX|WHOLE)' "$ui/core/adding.blood"; } > "$p/app/adding.blood"
# A watch's phone and the vault's other device, with what they stand on: as checks/watch/phone/stage.py takes it.
cp "$here/wrist.blood" "$p/app/"; for f in wrist helper; do cp "$root/blood/watch_phone/$f.blood" "$p/app/watch_$f.blood"; done
{ echo "namespace app.link"; echo; sed -n '/^pub service Link {/,/^}/p' "$ui/core/link.blood"; } > "$p/app/link_service.blood"
{ echo "namespace app.pieces"; awk '/^pub fn whole\(move o/ { on = 1 } /^fn digits_of\(/ { on = 0 } on' "$ui/core/pieces.blood"; } > "$p/app/pieces.blood"
{ echo "namespace app.beside"; echo -n "pub "; grep '^fn number(m: app.link.In, k: str)' "$ui/core/beside.blood"; } > "$p/app/beside.blood"
awk '/^\/\/ -+ the parts that wait/ { exit } { print }' "$ui/core/cosigners.blood" > "$p/app/cosigners.blood"
# What a released device sends of files and addresses, and the lists beside the vault.
cp "$here/given.blood" "$p/app/"
{ echo; part core/device.blood "pub struct Kept"; } >> "$p/app/stand-ins.blood"
A=core/auto.blood; { echo "namespace app.parts"; grep '^const BLOB_MOST' "$ui/$A"; part $A "pub struct Coming"; part $A "pub struct Pieces" | sed 's/{ asked/{ pub asked/; s/ awaited/ pub awaited/'; for f in new settled left came; do part $A "pub fn Pieces.$f("; done; } > "$p/app/parts.blood"
D=core/addresses.blood; { sed -n '/^namespace/,/^\/\/ -* where they lie/p' "$ui/$D"; part $D "pub fn of_vault("; part $D "fn into_vault("; } | sed '/^pub fn say_own(/d; /^pub fn Book.say_all(/,/^}/d' > "$p/app/addresses.blood"
{ echo "namespace app"; grep '^pub const HAS_IROH' "$ui/core/open_road.blood"; } > "$p/app/has.blood"
H=core/ssh.blood; { echo "namespace app.sshlist"; part $H "pub struct Listed"; for f in "pub fn encode(" "pub fn decode(" "fn all_of(" "fn un64("; do part $H "$f"; done; } > "$p/app/sshlist.blood"
F=core/fill.blood; { echo "namespace app.listed"; sed -n '/^@derive/,$p' "$root/blood/ui_shell/listed.blood" | awk '/^pub service/ { exit } { print }'; echo "pub enum Job { List { passkeys: Vec<Passkey>, logins: Vec<Code> } }"; for f in "fn list_put(" "pub fn list_text(" "fn list_raw(" "pub fn listed_before("; do part $F "$f"; done; } | sed 's/ui_shell\.\(listed\|jobs\)\.//g' > "$p/app/listed.blood"
N=core/inbox.blood; { echo "namespace app.saves"; for f in "pub fn is_hash(" "pub fn hashes_in(" "fn texts_of("; do part $N "$f"; done; for f in "fn as_json(" "fn as_text("; do echo -n "pub "; part core/released.blood "$f" | sed 's/app\.inbox\.//g'; done; } > "$p/app/saves.blood"
[ -z "${FZ_EDIT:-}" ] || { cp "$p/$FZ_FILE" "$out/before"; sed -i "$FZ_EDIT" "$p/$FZ_FILE"; ! cmp -s "$out/before" "$p/$FZ_FILE" || { echo "the edit changed nothing"; exit 1; }; }
sed -i 's/symbols: \[/symbols: ["fz_*", /' "$p/package.blood"
(cd "$p" && blood build vulti_mac --release --emit staticlib ${san:+--asan} -o "$out/$name.a") > "$out/$name.log" 2>&1 || { head -80 "$out/$name.log"; exit 1; }
clang -O2 -g -DAPP -fsanitize=${san}fuzzer "$here/../net/net.c" "$out/$name.a" -o "$out/$name" -lm -lpthread -ldl
echo "built $out/$name"
