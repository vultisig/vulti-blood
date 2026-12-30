**The three largest blockers of step 2 (pins to 0.0.27):**

1. A secret left in memory on 0.0.27 (the secure session) blocks the pin until `vulti-wip/review-secure` `1d34da54c` is on main.
2. The quick rebuild leaves residue on 0.0.27; its mend `129b83872` is not verified on the pin.
3. The pins are not moved and no core re-proof on 0.0.27 is reported for the shared apps (columns C and V); only Wear has run it.

Reported 30 December and not on any page read here: the upgrade session ran the slow gate part green on main `1a70d7dc`.
