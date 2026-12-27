cd SCRATCH/mac3/e69; B=vbs/target/ui-secure; board=vulti-ui-secure-probe; export BLOOD_UI_TEST_PASTEBOARD=$board
rm -f sec/cin; mkfifo sec/cin; UISEC_HOOKS=1 UISEC_LIMIT=60 sec/uisec-copy < sec/cin > sec/copy.log 2>&1 & p=$!; exec 3> sec/cin; sleep 2
b(){ echo "$1: $($B/look board $board)   | $($B/ax $p tree | grep -oE 'holds [0-9]+ characters')"; }; k(){ echo "$1" >&3; sleep .6; }
$B/look put $board; $B/ax $p focus:AXSecureTextField > /dev/null; sleep .5; k "type hunter7431"; b "typed, another program's word of 4 on the board"
k "cmd a"; k "cmd c"; b "behind dots, all selected, Cmd+C"; k "cmd x"; b "behind dots, Cmd+X"
k "cmd 7"; k "cmd a"; k "cmd c"; b "revealed, all selected, Cmd+C"; sleep 4.2; b "4.2 s later"
k "cmd a"; k "cmd x"; b "revealed, all selected, Cmd+X"; sleep 4.2; b "4.2 s later"
exec 3>&-; kill $p; rm -f sec/cin
