wait	locked	8
axout	AXEnhancedUserInterface
waitfile	/x/u2.png	30
sleep	0.3
drop	/x/u2.png
wait	unlocked	30
wait	scanning	60
state
waitfile	/x/u3.png	10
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
