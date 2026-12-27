wait	locked	8
axout	AXEnhancedUserInterface
press	Unlock
wait	namefalse	3
type	Vault name	blood test one
press	Unlock
wait	hosting	10
sleep	0.4
savekey	/x/u2.png
wait	unlocked	30
sleep	1
expect	not saved	5
sleep	0.6
press	Export emergency key
expect	Needs both devices	3
sleep	0.6
press	Export
wait	showqr	15
sleep	0.4
savekey	/x/u3.png
wait	emergencypicture	45
state
sleep	1
press	picture 3
waitpicture	40
savekey	/x/newkey.png
press	Check
expect	Check your emergency key	5
drop	/x/newkey.png
expect	Emergency key checked	30
press	Done
wait	unlocked	5
state
sleep	4
press	Lock
wait	locked	5
end
