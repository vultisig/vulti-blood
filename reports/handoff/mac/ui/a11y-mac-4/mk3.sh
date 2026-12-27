printf 'say\tthe repeats arrive: 20 letters in Search, Delete held for 1 press and 12 repeats\nsetfocus\tSearch\tAXTextField\nwait\t.3\ntype\taaaaabbbbbcccccddddd\nwait\t.4\nfocus\nhold\t51\t12\tDone\nfocus\nhold\t51\t15\tDone\nfocus\n'
for i in 1 2 3; do for k in 36:Return 49:Space; do for b in Settings Inbox; do printf "say\t${k#*:} held on $b, $i\nkey\t53\nwait\t.8\nsetfocus\t$b\tAXButton\nwait\t.4\nhold\t${k%:*}\t45\tDone\nfocus\nkey\t53\nwait\t.8\nfocus\n"; done; done
printf "say\tReturn held on Done of Settings, opened from its button, $i\nsetfocus\tSettings\tAXButton\nwait\t.3\nkey\t36\nwait\t.8\nsetfocus\tDone\tAXButton\nwait\t.3\nhold\t36\t45\tDone\nfocus\nkey\t53\nwait\t.6\n"
printf "say\tReturn held on Done of Inbox, $i\nsetfocus\tInbox\tAXButton\nwait\t.3\nkey\t36\nwait\t.8\nsetfocus\tDone\tAXButton\nwait\t.3\nhold\t36\t45\tDone\nfocus\nkey\t53\nwait\t.6\n"
done
