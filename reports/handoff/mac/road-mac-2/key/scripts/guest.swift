wait	locked	8
axout	AXEnhancedUserInterface
waitfile	/x/u2.png	30
sleep	0.3
drop	/x/u2.png
wait	unlocked	30
waitfile	/x/u3.png	40
sleep	0.3
wait	scanning	6
press	Lock
wait	locked	5
sleep	0.6
press	Scan
wait	scanning	5
sleep	0.3
drop	/x/u3.png
wait	emergencypicture	45
expect	Made on	90
state
expect	Checked on	60
press	Done
wait	unlocked	5
state
press	Lock
wait	locked	5
end
