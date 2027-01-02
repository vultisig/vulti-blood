# Sourced by rounds.sh and kills.sh: an emulator that is up, with its network cut, and the three packages of one folder ($W: maker.apk, ours.apk, clip.apk).
# ADB names adb, ANDROID_SERIAL the emulator. Everything that is found wrong is said and counted in `bad`; nothing ends before it is counted.
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd); root=$(cd "$here/../../.." && pwd); W=$(cd "${1:?the folder with the three packages}" && pwd); S=$W/seen; mkdir -p "$S"
P=org.vulti.app R=/data/data/org.vulti.app bad=0; : "${ADB:?}" "${ANDROID_SERIAL:?}"; export ANDROID_SERIAL
say() { echo "$(date -u +%T) $*"; }; wrong() { say "WRONG: $*"; bad=$((bad + 1)); }
a() { timeout "${T:-120}" "$ADB" "$@" < /dev/null; }; sh_() { a shell "$@" 2> /dev/null | tr -d '\r'; }
# The emulator's own graphics fall now and then when an app that draws is killed (its log: "Failed to find ColorBuffer"). That is no finding about an app: the same device is
# started again (AGAIN, a command), `fell` counts it, and what was under way is done once more. Without AGAIN, or past 12 times, the run ends there and says so.
fell=0
booted() { sh_ cat /proc/sys/kernel/random/boot_id; }
alive() { # the same boot of the same device, and root: after a reset of its own it answers, but shows nobody the app's files
    for _ in 1 2 3; do [ "$(sh_ id -u)" = 0 ] && [ "$(booted)" = "$boot" ] && return 0; now_=$(booted); [ -z "$now_" ] || [ "$now_" = "$boot" ] || break; "$ADB" reconnect offline > /dev/null 2>&1; sleep 4; done
    fell=$((fell + 1)); [ $fell -le 15 ] || { say "THE EMULATOR DOES NOT HOLD: nothing after this counts, and $bad WRONG before it"; exit 3; }
    if [ -n "$(booted)" ]; then say "the emulator has started itself anew ($fell)"
    else [ -n "${AGAIN:-}" ] || { say "THE EMULATOR IS GONE: nothing after this counts, and $bad WRONG before it"; exit 3; }
        say "the emulator fell ($fell): started again"; pkill -9 -f qemu-system || :; sleep 3; rm -f "${AVD_LOCKS:-/nowhere}"/*.lock; $AGAIN > "$S/again" 2>&1 || { tail -5 "$S/again"; say "THE EMULATOR DOES NOT COME BACK: $bad WRONG before it"; exit 3; }; fi
    for _ in $(seq 60); do [ "$(sh_ getprop sys.boot_completed)" = 1 ] && break; sleep 3; done; sleep 8; a root > /dev/null; sleep 3; a wait-for-device; open_; sleep 5
    for _ in $(seq 20); do sh_ "ls $R/no_backup/vulti/homes" | grep -q 0 && break; sh_ 'input keyevent WAKEUP; sleep 1; wm dismiss-keyguard; sleep 2; input text 1234; input keyevent 66; sleep 3'; done; boot=$(booted)
    [ "$(sh_ getprop sys.user.0.ce_available)" = true ] || { say "THE PHONE STAYS LOCKED: nothing after this counts, and $bad WRONG before it"; exit 3; }   # locked, no file of the app's can be seen
    [ "$(sh_ id -u)" = 0 ] && [ "$(sh_ settings get global airplane_mode_on)" = 1 ] || { echo "no root, or the network is not cut"; exit 1; }
    store files-r; say "after it $(wc -l < "$S/files-r") files lie in the app's folder$([ ! -s "$S/theirs" ] || echo ", of 26.9's $(grep -cxFf "$S/theirs" <(cut -c67- "$S/files-r")) of $(wc -l < "$S/theirs")")"; }
# Before anything counts: the looks can see. A list with one sum changed, one file gone and one key gone has to give just those.
looks_see() { : > "$S/theirs"; for f in a b c; do echo "./homes/0/$f" >> "$S/theirs"; done; z=$(printf '0%.0s' $(seq 64)); o=$(printf '1%.0s' $(seq 64))
    printf '%s  ./homes/0/a\n%s  ./homes/0/b\n%s  ./homes/0/c\n' $z $z $z > "$S/t1"; printf '%s  ./homes/0/a\n%s  ./homes/0/b\n' $z $o > "$S/t2"
    [ "$(spoiled t1 t2 | tr '\n' ' ')" = './homes/0/b ./homes/0/c ' ] && [ -z "$(spoiled t1 t1)" ] && [ "$(beyond t1 t2 | tr '\n' ' ')" = './homes/0/b ./homes/0/c ' ] || { echo "the looks do not see a changed file"; exit 1; }
    for f in store prefs keys chosen net gone masked theirs; do declare -F $f > /dev/null || { echo "no $f"; exit 1; }; done; rm -f "$S"/t1 "$S"/t2 "$S/theirs"; echo "the looks see a changed and a missing file"; }
ready() {
    looks_see
    a root > /dev/null; sleep 3; a wait-for-device; [ "$(sh_ id -u)" = 0 ] || { echo "no root shell"; exit 1; }
    sh_ 'cmd connectivity airplane-mode enable; svc wifi disable; svc data disable; settings put system screen_off_timeout 2147483000; ' > /dev/null
    # Android 12's own prompt for the PIN stays in front for good after a few uses on an emulator; there its animations are left on, in case its going away hangs on them.
    sdk=$(sh_ getprop ro.build.version.sdk); [ "$sdk" = 31 ] || sh_ 'settings put global window_animation_scale 0; settings put global transition_animation_scale 0; settings put global animator_duration_scale 0' > /dev/null
    [ "$(sh_ settings get global airplane_mode_on)" = 1 ] || { echo "the network is not cut"; exit 1; }
    sh_ 'locksettings set-pin 1234' ; a install -r "$W/clip.apk" | tail -1; open_; boot=$(booted)
}
open_() { for _ in 1 2 3 4 5 6; do # past the lock screen
    sh_ 'dumpsys window' | grep -qE '(isKeyguardShowing|mShowingLockscreen|KeyguardShowing)=true' || return 0
    sh_ 'input keyevent WAKEUP; sleep 1; wm dismiss-keyguard; sleep 2; input text 1234; input keyevent 66; sleep 3'; done; echo "still locked"; exit 1; }
front() { sh_ 'dumpsys window' | grep mCurrentFocus | tail -1; }
# The phone's owner: gives Android's own prompt the PIN whenever one has been in front for a moment. One after another may come.
pin() { # Android 12: key after key as a hand does it, into an emptied field, and after a refusal half a minute of nothing, as Android locks the PIN after some
    if [ "${sdk:-}" = 31 ]; then sh_ 'for i in 1 2 3 4 5 6 7 8; do input keyevent 67; done; for k in 8 9 10 11; do input keyevent $k; sleep 0.4; done; sleep 0.5; input keyevent 66'; echo pin >> "$S/pins"; sleep 4; front | grep -q Biometric && sh_ 'uiautomator dump /sdcard/p.xml > /dev/null 2>&1; cat /sdcard/p.xml' | grep -qiE 'wrong|too many|try again' && { echo refused >> "$S/pins"; sleep 32; }
    else sh_ 'input text 1234; input keyevent 66' && echo pin >> "$S/pins"; sleep 1; fi; }
owner() { while :; do front | grep -q Biometric && { sleep 1; front | grep -q Biometric && pin; }; sleep 0.5; done; }
owner_comes() { : > "$S/pins"; owner > /dev/null 2>&1 & OWNER=$!; }; owner_goes() { kill "$OWNER" 2> /dev/null; wait "$OWNER" 2> /dev/null; }
why() { # what stands in front, and what Android says of its prompt
    say "in front: $(front)"; printf 'list\n' | walk 2>&1 | masked | head -20; a logcat -d -v time | grep -E 'Biometric|AuthContainer|AuthController|LockSettings|[Gg]atekeeper|keystore2.*(rror|uth)|ANR in|isn.t responding' | tail -40 | cut -c1-230; }
maker() { # OP VAULTS NAME: the released app's own code makes the vaults or opens them
    open_; sh_ "rm -f $R/files/maker.txt; am force-stop $P; am start -W -n $P/com.vulti.app.Maker --es op $1 --ei vaults $2 --ez extras ${EXTRAS:-false}" > /dev/null; owner_comes
    for _ in $(seq 150); do sh_ "cat $R/files/maker.txt" | grep -qE '^(DONE|FAILED)' && break; sleep 2; done; owner_goes
    sh_ "cat $R/files/maker.txt" | masked > "$S/$3"; sed 's/^/    /' "$S/$3"; echo "    (the PIN was asked $(grep -c pin "$S/pins") times, refused $(grep -c refused "$S/pins"))"
    grep -q "^DONE $1" "$S/$3" || { wrong "26.9: $1 did not end well"; a logcat -d -s MAKER AndroidRuntime:E | masked | tail -25; printf 'shot fail-maker\n' | walk > /dev/null; why; }; sh_ "am force-stop $P"; }
# The log and what is kept of a run are public: of a password, a code or a phrase only a mark is written, the same for the same word.
masked() { python3 -c 'import hashlib,re,sys
m = lambda w: "#" + hashlib.sha256(w.encode()).hexdigest()[:8]
for l in sys.stdin: sys.stdout.write(re.sub(r"Test-[^\s|,\]]+", lambda x: m(x[0]), re.sub(r"(Passphrase = ).*", r"\1(the phrase)", l)))'; }
net() { sh_ "cd $R/no_backup; stat -c '%n %s %Y' vulti/tailcat.json; for f in network.bin network-iroh.bin vulti/network.bin vulti/network-iroh.bin; do [ ! -f \$f ] || sha256sum \$f; done" > "$S/$1"; }   # the address of 26.9 with its time, and ours own
store() { sh_ "cd $R/no_backup/vulti && find . -type f | sort | xargs sha256sum" > "$S/$1"; }          # the released app's files, as they lie there
prefs() { sh_ "cd $R/shared_prefs && ls | sort | xargs sha256sum" > "$S/$1"; }
keys() { u=$(sh_ "stat -c %u $R"); sh_ "sqlite3 /data/misc/keystore/persistent.sqlite \"select id, alias from keyentry where namespace = $u and alias is not null order by id\"" | tr '|' ' ' > "$S/$1"; }   # read on the phone: of a copy, the base and its log come one after the other, and a row can be missing in between
spoiled() { gone "$1" "$2" | cut -c67- | grep -xFf "$S/theirs" | grep -vxE '(\./homes/[01]/|\./)main\.roster' || :; }   # files of 26.9's that are changed or gone ("theirs": those that lay there before ours ever ran). main.roster may: ours adds a field (vault_sum)
chosen() { for s in autofill_service credential_service credential_service_primary; do echo "$s $(sh_ settings get secure $s)"; done > "$S/$1"; }   # who fills passwords and keeps passkeys, as the person chose it
gone() { grep -vxFf "$S/$2" "$S/$1" || :; }                                                            # lines of $1 that $2 has not
put() { T=300 a install -r ${2:-} "$W/$1.apk" | tail -1 | grep -q Success || { wrong "$1 does not install over what is there"; a install -r ${2:-} "$W/$1.apk"; }; }
preferences() { # as 26.9 writes them itself when a person has set them
    n=$(sh_ 'cut -d. -f1 /proc/uptime'); h='<?xml version="1.0" encoding="utf-8" standalone="yes" ?>'; p=$(mktemp -d)
    echo "$h<map><string name=\"get\">3.25 20.5 $n.5</string></map>" > "$p/throttle.xml"
    echo "$h<map><boolean name=\"breach_check\" value=\"true\" /><boolean name=\"remind_unsynced\" value=\"false\" /></map>" > "$p/settings.xml"
    echo "$h<map><int name=\"words\" value=\"5\" /><boolean name=\"digits\" value=\"false\" /></map>" > "$p/generator.xml"
    echo "$h<map><boolean name=\"seen.HowItWorks\" value=\"true\" /><boolean name=\"seen.Autofill\" value=\"true\" /></map>" > "$p/help.xml"
    echo "$h<map><string name=\"last\">02:00:00:00:00:01</string></map>" > "$p/watch-link.xml"
    # The phone's address on the net, made up, in the released app's form (keys of nobody: blood/ui_app/tests/net_identity_tests.blood has the same).
    echo '{"v":1,"private_key":"privkey:old","preshared_key":"psk:old","address":"tcMadeUp","at":7,"iroh_key":"AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8="}' > "$p/tailcat.json"
    sh_ "am force-stop $P; mkdir -p $R/shared_prefs"; for f in "$p"/*.xml; do a push "$f" "$R/shared_prefs/" > /dev/null 2>&1; done; sh_ "ls $R/no_backup/vulti/tailcat.json" | grep -q '^/' || a push "$p/tailcat.json" "$R/no_backup/vulti/tailcat.json" > /dev/null 2>&1; rm -rf "$p"   # only where 26.9 has made none itself
    u=$(sh_ "stat -c %u $R"); sh_ "cd $R/no_backup/vulti; chown $u:$u tailcat.json; chmod 600 tailcat.json; restorecon tailcat.json"; sh_ "cd $R; chown -R $u:$u shared_prefs; chmod 771 shared_prefs; chmod 660 shared_prefs/*.xml; restorecon -R shared_prefs"; }
local_only() { u=$(sh_ "stat -c %u $R"); f=$R/no_backup/vulti/local-only; sh_ "echo > $f; chown $u:$u $f; chmod 600 $f; restorecon $f; ls -l $f" | grep -q local-only || { echo "local-only is not there"; exit 1; }; }
walk() { ADB=$ADB python3 "$root/android/ui_shell/emulator/walk.py" --online -p $P --activity com.vulti.app.MainActivity --shots "$S" -d "$ANDROID_SERIAL" -v - ; }
# What opening a vault writes, and no start alone: that vault's log, its one slot (this device's uses), its activity and what Get reads; `front`, when the other vault is
# brought to the front. Everything else of 26.9's stays byte for byte, main.vault, home.json, identity-pq.bin, tailcat.json and every other slot among it.
beyond() { spoiled "$1" "$2" | grep -vxE '\./homes/[01]/(main\.log|activity\.bin|quick(-memo|-decoy)?\.bin|slots/[0-9a-f]+)|\./front' || :
    for h in 0 1; do m=$(spoiled "$1" "$2" | grep -c "^./homes/$h/slots/"); [ "$m" -le 1 ] || echo "$m slots of vault $h"; done; }
theirs() { cut -c67- "$S/$1" | grep -vxF ./local-only > "$S/theirs"; }
ours_starts() { # no more than a start, without anybody at it
    sh_ "am force-stop $P; pm grant $P android.permission.CAMERA"; open_; sh_ "am start -W -n $P/com.vulti.app.MainActivity" | grep TotalTime; sleep 12; sh_ "am force-stop $P"; }
ours_opens() { alive; was_fell=$fell # NUMBER NAME [login]: our app, from its start to the vault's list, with the vault's code from the clipboard; with `login` one is added
    sh_ "am force-stop $P; pm grant $P android.permission.CAMERA"; open_; sh_ "am start -W -n test.clip/.Put --es text '$(sh_ "cat $R/files/code$1.txt")'" > /dev/null; sleep 2; owner_comes
    at=$(sh_ "cat $R/no_backup/vulti/front" | tr -dc 01); [ "${at:-0}" = "$1" ] && turn='see Unlock' || turn='tap Switch to*'      # two vaults: the one in front is opened
    # Until 27.8 the page after Unlock has a line for the code, from 27.9 on a button.
    printf '%s\n' open 'see Unlock 60' "$turn" 'wait 3' "shot $1-locked" 'tap Unlock' 'see Open with your key 30' 'wait 1' list | walk > "$S/way-$1" 2>&1; by='Have a code*'; ! grep -q '| Scan code' "$S/way-$1" || by='Scan code'
    printf '%s\n' "tap $by" 'see Paste 30' 'tap Paste' 'see Passphrase 30' \
        'field Passphrase = test phrase nine lamps' "field Vault name = $2" 'tap Open' 'see Opened with your key 60' "shot $1-open" list 'shell input swipe 360 1200 360 500 400' 'wait 2' list \
        'shell input swipe 360 1200 360 500 400' 'wait 2' list | walk 2>&1 | masked > "$S/open-$1"; rc=$?
    if [ $rc = 0 ] && [ "$1" = 0 ] && [ "${EXTRAS:-}" = true ]; then # (the code's page ticks, and uiautomator waits for a quiet screen: it is read from its picture)
        # what is no plain login: the code as it stands for now, the passkey's login, the file
        printf '%s\n' 'shell input swipe 360 500 360 1400 300' 'wait 1' 'shell input swipe 360 500 360 1400 300' 'wait 1' 'tap code.example*' 'wait 3' "shot $1-code" back 'wait 2' 'tap Files' 'see a test file* 20' list "shot $1-files" 'tap Passwords' 'see key.example* 20' | walk > "$S/more-$1" 2>&1 && now=$(sh_ date +%s) && { tesseract "$S/$1-code.png" "$S/ocr" --psm 11 > /dev/null 2>&1; cat "$S/ocr.txt" >> "$S/more-$1"; } &&
            said=$(python3 - "$S/more-$1" "$now" << 'P'
import base64, hashlib, hmac, re, struct, sys
k, now = base64.b32decode("JBSWY3DPEHPK3PXP"), int(sys.argv[2])
def code(n): d = hmac.new(k, struct.pack(">Q", n), hashlib.sha1).digest(); o = d[-1] & 15; return "%06d" % ((struct.unpack(">I", d[o:o + 4])[0] & 0x7fffffff) % 10**6)
seen = re.sub(r"(?<=\d)\s(?=\d)", "", open(sys.argv[1]).read()); print("the code is right" if any(code(now // 30 - i) in seen for i in range(5)) else "the code is NOT there")
P
) || said="the code, the file or the passkey's login is NOT there"; say "ours, beside the logins: $said; the file and the passkey's login $(grep -q 'see key.example' "$S/more-$1" && echo there || echo looked for)"
        case $said in *NOT*) wrong "$said"; grep -E '\||FAILED|not there' "$S/more-$1" | sed -E 's/[0-9]{3} ?[0-9]{3}/(digits)/' | tail -40 ;; esac; fi
    if [ $rc = 0 ] && [ "${3:-}" = login ]; then
        printf '%s\n' 'shell input swipe 360 500 360 1400 300' 'wait 2' 'at 634 1258' 'tap Login' 'field Site = after.update.example' 'field Username = zoe' 'field Password = Test-of-ours' "shot $1-form" 'tap Save' 'see update.example* 40' "shot $1-saved" list |
            walk 2>&1 | masked > "$S/login-$1" || wrong "ours does not add a login"; sed 's/^/    /' "$S/login-$1" | head -90; fi
    owner_goes
    [ $rc = 0 ] || { alive; [ $fell = $was_fell ] || { ours_opens "$@"; return; }; wrong "ours does not open the $2"; tail -45 "$S/open-$1"; printf 'shot fail-%s\n' "$1" | walk > /dev/null; return 1; }
    # A page shows some of them, and a screen that was not quiet reads as an empty one: on down the list, then up again, until all 12 have been read.
    for t in 1 2 3 4 5 6 7 8 9; do [ "$(grep '|' "$S/open-$1" | grep -oE 'site[0-9]+\.example' | sort -u | wc -l)" -lt 12 ] || break; [ $t -le 3 ] && way='1200 360 500' || way='500 360 1200'; printf '%s\n' "shell input swipe 360 $way 400" 'wait 2' list | walk 2>&1 | masked >> "$S/open-$1"; done
    local n t; n=$(grep '|' "$S/open-$1" | grep -oE 'site[0-9]+\.example' | sort -u | wc -l); [ -n "${keep:-}" ] || sh_ "am force-stop $P"; say "ours opens the $2: $n of its 12 logins seen"; [ "$n" = 12 ] || wrong "not all logins of the $2 seen"; }
