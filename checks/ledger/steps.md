**The three largest blockers of step 2 (pins to 0.0.27):**

1. The pins are not moved: the gate session reports "pins moved" still to come at `658cd59e`.
2. No core re-proof on Blood 0.0.27 is reported for the shared apps (columns C and V): only Wear has run it, arm64 alone.
3. Step 1 does not hold by itself: main has moved past the green commit, and `verification/check-evidence.py` was red on it.
