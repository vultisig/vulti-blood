#!/bin/bash
# accounts.sh PROGRAMS      in Git Bash on a real Windows, as an administrator: the folder that the accounts of one PC share (accounts_win.blood, c/shared.c), asked
# as two plain accounts that are made for it and taken away again: for a machine that is thrown away. The first owns a vault, the second is a member.
set -u; export MSYS2_ARG_CONV_EXCL='*'; p=$(cd "$1" && pwd) t=$(mktemp -d); N=VultiAccountsTest; Q="C:\\Users\\Public\\$N"; d=/c/vulti-accounts-test; D='C:\vulti-accounts-test'
mkdir -p "$d"; cp "$p/keys-port.exe" "$p/as.exe" "$d/"
is() { local got; got=$(cat); if [ "$got" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: \"${got:0:300}\", not \"$2\"" | tr '\n' ' '; echo; fi | tee -a "$t/lines"; }
W=Vb1x$RANDOM$RANDOM; net user vulti-a "$W" /add '/fullname:Ann Example' > /dev/null && net user vulti-b "$W" /add > /dev/null || { echo "no accounts could be made"; exit 1; }
sid() { powershell -NoProfile -c "(Get-LocalUser $1).SID.Value" | tr -d '\r'; }; A=$(sid vulti-a) B=$(sid vulti-b); A=${A##*-} B=${B##*-}; M=0123456789abcdef
as() { local u=$1; shift; "$d/as.exe" "vulti-$u" "$W" "$@" 2>&1 | tr -d '\r'; }; f() { local u=$1; shift; as "$u" "$D\\keys-port.exe" accounts $N "$@"; }; both() { printf '%s\n' "$@"; }
sh() { as "$1" 'C:\Windows\System32\cmd.exe' /c "$2" > /dev/null; }
f a me | is "an account is known by the last number of its SID" "$A"
f b me name $A name $B name 513 name 4000000 | is "another by its full name, else by its short one; a group is nobody" "$(both $B 'Ann Example' vulti-b nobody nobody)"
f a names . read people/$A.json write people/$A.json card names . names people read people/$A.json | is "a file and the folders on its way" "$(both '' nothing written people $A.json "$A card")"
f b read people/$A.json owner people/$A.json | is "the other account reads it, and whose it is" "$(both "$A card" $A)"
f b write people/$A.json false remove people/$A.json write people/$B.json mine names people | is "it neither writes over it nor removes it, and lays its own beside it" "$(both 'not written' 'not gone' written "$(both "$A.json" "$B.json" | sort | paste -sd' ')")"
# First that the same commands do it to a file of the account's own.
f b write people/try.json x > /dev/null; sh b "echo y>>$Q\\people\\try.json"; f b read people/try.json | is "the commands of Windows change a file of one's own" "$B xy"
sh b "ren $Q\\people\\try.json tried.json"; f b names people | is "and rename it" "$(both $A.json $B.json tried.json | sort | paste -sd' ')"; sh b "del /f /q $Q\\people\\tried.json"; f b names people | is "and remove it" "$(both $A.json $B.json | sort | paste -sd' ')"
sh b "echo x>>$Q\\people\\$A.json"; sh b "del /f /q $Q\\people\\$A.json"; sh b "ren $Q\\people\\$A.json x.json"; sh b "takeown /f $Q\\people\\$A.json"; sh b "icacls $Q\\people\\$A.json /grant vulti-b:F"; sh b "rmdir /s /q $Q\\people"; sh b "ren $Q\\people other"; f b write people/$B.json mine > /dev/null
f a read people/$A.json owner people/$B.json remove people/$B.json | is "but not another's; and who made the folder does not remove another's card" "$(both "$A card" $B 'not gone')"
f a write shares/$B/$M.bin package write shares/$B/$M.blobs/one blob names inbox | is "a package for the other, and with it the vault's inbox" "$(both written written $M)"
f b read shares/$B/$M.bin read shares/$B/$M.blobs/one remove shares/$B/$M.bin write shares/$B/$M.seen seen | is "who takes it, leaves it, and says so" "$(both "$A package" "$A blob" 'not gone' written)"
f b write inbox/$M/1.notes n write inbox/$M/1.bin save names inbox/$M | is "a save of the other's in the inbox" "$(both written written '1.bin 1.notes')"
f a read inbox/$M/1.bin remove inbox/$M/1.bin remove inbox/$M/1.notes names inbox/$M | is "which the vault's owner takes in and away" "$(both "$B save" gone gone '')"
f a remove shares/$B/$M.seen folder shares/$B/$M.blobs remove shares/$B/$M.blobs/one folder shares/$B/$M.blobs folder shares/$B/$M.blobs | is "the package's folder is the owner's to empty, and only an empty one goes" "$(both gone 'not gone' gone gone 'not gone')"
f a write shares/$B/$M.removed '' read shares/$B/$M.removed write shares/$B/$M.bin again read shares/$B/$M.bin | is "an empty file, and one in the place of another" "$(both written "$A " written "$A again")"
f a big shares/$B/big 1048576 read shares/$B/big big shares/$B/big 1048577 read shares/$B/big owner shares/$B/big | is "one that is too long is neither read nor anybody's" "$(both written "$A 1048576 bytes" written nothing nobody)"
f b many inbox/$M 3000 names inbox/$M | is "3000 files" "$(both '3000 written' '3000 names, 1000.bin to 3999.bin')"
# Links: a junction, which any account can make, on the way and in the place of a file.
sh b "mkdir $Q\\inbox\\$M\\real"; sh b "echo x>$Q\\inbox\\$M\\real\\f"; sh b "mklink /J $Q\\inbox\\$M\\link $Q\\inbox\\$M\\real"; sh b "mklink /J $Q\\shares\\trap C:\\Windows"
f a owner inbox/$M/real/f owner inbox/$M/link/f read inbox/$M/link/f names inbox/$M/link write inbox/$M/link/g x read inbox/$M/link folder inbox/$M/link | is "nothing is read, listed or written through a link" "$(both $B nobody nothing '' 'not written' nothing 'not gone')"
f a names shares/trap read shares/trap/win.ini write shares/trap/x y names inbox/$M/real remove inbox/$M/link | is "nor through one that leads out; and a link is removed, not what it leads to" "$(both '' nothing 'not written' f gone)"
f a owner inbox/$M/real/f | is "which is still there" $B
f a read ../x read people/../people/$A.json read "people\\$A.json" read people/$A.json: write people/$A.json:s x write 'people/a*' x write people// x read people/. | is "no path but of plain names" "$(both nothing nothing nothing nothing 'not written' 'not written' 'not written' nothing)"
powershell -NoProfile -c "(Get-Acl '$Q').Sddl" | tr -d '\r' | sed "s/$(sid vulti-a)/ME/g; s/^O:.*D:\(P[A-Z]*\)/\1/" | sed 's/^PAI/P/; s/(/\n(/g' | sort | tr -d '\n' | is "the folder's rights are the released app's" "$(printf '%s\n' P '(A;OICI;FA;;;SY)' '(A;OICI;FA;;;BA)' '(A;;0x1701af;;;ME)' '(A;OICIIO;FA;;;CO)' '(A;;0x1200af;;;BU)' '(A;OICIIO;FR;;;BU)' | sort | tr -d '\n')"
# An administrator's file is not of an account that shares.
echo x > /c/Users/Public/$N/people/admin.json; powershell -NoProfile -c "\$a = Get-Acl '$Q\\people\\admin.json'; \$a.SetOwner([System.Security.Principal.NTAccount]'BUILTIN\\Administrators'); Set-Acl '$Q\\people\\admin.json' \$a"
f a owner people/admin.json read people/admin.json | is "a file of a group is nobody's" "$(both nobody nothing)"
net user vulti-a /delete > /dev/null; net user vulti-b /delete > /dev/null; rm -r /c/Users/Public/$N "$d"
good=$(grep -c '^ok ' "$t/lines") bad=$(grep -c '^FAIL' "$t/lines"); echo "$good good, $bad bad"; [ "$bad" = 0 ] && [ "$good" = 23 ]
