#!/bin/bash
# t1.sh PROGRAMS MINUTES      letters and counts.
set -u; export MSYS2_ARG_CONV_EXCL='*'; p=$(cd "$1" && pwd) t=$(mktemp -d); N=VultiT1; Q="C:\\Users\\Public\\$N" q=/c/Users/Public/$N; d=/c/vulti-t1; D='C:\vulti-t1' K=40; end=$((SECONDS + $2 * 60)); C='C:\Windows\System32\cmd.exe'
declare -A n=() h=() r=() g=() o=(); for x in a b c d e; do n[$x]=0 h[$x]=0 r[$x]=0 g[$x]=0 o[$x]=0; done; mkdir -p "$d"; cp "$p/keys-port.exe" "$p/as.exe" "$d/"
as() { local u=$1; shift; "$d/as.exe" "vulti-$u" "$W" "$@" 2>&1 | tr -d '\r'; }
off() { net user vulti-a /delete; net user vulti-b /delete; rm -rf "$q" "$q-b" "$q-e"; } > /dev/null 2>&1
acls() { # FOLDER PATTERN: each file's number and its rights, in one line; of the folder itself, by acl
    icacls "$1\\$2" 2>&1 | tr -d '\r' | DIR="$1\\" awk 'index($0, ENVIRON["DIR"]) == 1 { $0 = substr($0, length(ENVIRON["DIR"]) + 1); f = $1; sub(/^[^ ]+ +/, "") } /:\(/ { sub(/^ +/, ""); s[f] = s[f] " " $0 } END { for (f in s) { x = f; sub(/\.json$/, "", x); print x "\t" s[f] } }'; }
acl() { icacls "$1" 2>&1 | tr -d '\r' | DIR="$1" awk 'index($0, ENVIRON["DIR"]) == 1 { $0 = substr($0, length(ENVIRON["DIR"]) + 1) } /:\(/ { sub(/^ +/, ""); s = s " " $0 } END { print s }'; }
count() { # LETTER BEFORE SAID: the numbers said
    local x=$1 k; n[$x]=$((n[$x] + K)); local most; most=$(cut -f2 "$2" | sort | uniq -c | sort -rn | sed -n '1s/^ *[0-9]* //p')
    for k in $(grep -oE '^y[0-9]+' "$3" | tr -d y); do h[$x]=$((h[$x] + 1)); [ "$(awk -F'\t' -v k="$k" '$1 == k { print $2 }' "$2")" = "$most" ] && r[$x]=$((r[$x] + 1)); done; echo "$most" >> "$t/$x.kinds"; }
made() { powershell -NoProfile -c "\$p = '$1'; New-Item -ItemType Directory \$p | Out-Null; \$s = New-Object Security.AccessControl.DirectorySecurity; \$s.SetSecurityDescriptorSddlForm(('O:{0}D:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;;0x1701af;;;{0})(A;OICIIO;FA;;;CO)(A;;$2;;;BU)(A;OICIIO;FR;;;BU)' -f (Get-LocalUser vulti-a).SID.Value)); Set-Acl \$p \$s"; }
i=0; off; while [ $SECONDS -lt $end ]; do
    if [ $((i % 25)) = 0 ]; then off; W=Vb1x$RANDOM$RANDOM; net user vulti-a "$W" /add > /dev/null && net user vulti-b "$W" /add > /dev/null || { echo x; exit 1; }; made "$Q-b" 0x1200af; made "$Q-e" 0x1200ef; fi; i=$((i + 1))
    w= v=; for k in $(seq $K); do w="$w write people/$k.json card" v="$v write people/$k.json false"; done; rm -rf "$q"
    as a "$D\\keys-port.exe" accounts $N $w > /dev/null; acls "$Q\\people" "*" > "$t/was"
    [ "$(wc -l < "$t/was")" = $K ] && g[a]=$((g[a] + 1)); as b "$D\\keys-port.exe" accounts $N $v | awk '$0 == "written" { print "y" NR }' > "$t/said"; count a "$t/was" "$t/said"; acl "$Q\\people" >> "$t/a.folder"
    for x in b c d e; do f=$Q-b; [ $x != e ] || f=$Q-e; rm -f "$q"-[be]/*
        as a "$C" /c "for /l %i in (1,1,$K) do @echo x>$f\\%i" > /dev/null; acls "$f" "*" > "$t/was"; [ "$(wc -l < "$t/was")" = $K ] && g[$x]=$((g[$x] + 1))
        case $x in b|e) s="(echo z>$f\\m) & (move /y $f\\m $f\\%i >nul 2>&1 && echo y%i)" ;; c) s="(del /f /q $f\\%i >nul 2>&1) & (if not exist $f\\%i echo y%i)" ;; d) s="(echo z>$f\\%i) 2>nul && echo y%i" ;; esac
        as b "$C" /c "for /l %i in (1,1,$K) do @($s)" > "$t/said"; count $x "$t/was" "$t/said"; acl "$f" >> "$t/$x.folder"; done
done
off; rm -rf "$d"; for x in a b c d e; do echo "$x n=${n[$x]} h=${h[$x]} r=${r[$x]} g=${g[$x]}/$i k=$(sed 's/[^ ]*vulti-[ab]:/A:/g' "$t/$x.kinds" | sort -u | wc -l) f=$(sed 's/[^ ]*vulti-[ab]:/A:/g' "$t/$x.folder" | sort -u | wc -l)"; done
for x in a b e; do sed 's/[^ ]*vulti-[ab]:/A:/g; s/BUILTIN.Administrators/B/g; s/NT AUTHORITY.SYSTEM/S/g; s/BUILTIN.Users/U/g; s/CREATOR OWNER/C/g' "$t/$x.kinds" "$t/$x.folder" | sort | uniq -c; done; powershell -NoProfile -c '[Environment]::OSVersion.Version.ToString()'
