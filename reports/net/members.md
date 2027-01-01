# Shared once, found by all

1 January 2027. A vault on several devices is shared once, by a code, from one of them. Does the guest, another person's device or a bot, come to every other device of the vault by itself, and do they know it? It does, in seconds. Before this work it took up to a minute a step wherever the two were not on one local network, and four things did not work at all.

Whole apps on Linux, each in a network of its own on one machine, with test vaults: three owner's devices A, B and C and a guest. `checks/net/members/found.py` runs it; its README says how. No phone and no real network was in it. The rows from the real internet are the traveller's, and marked.

## Times

Seconds: median, and the slowest. "Before" is the app of main at 89cf73697, "26.9" the released app on both sides, each one run. "Now" is vulti-wip/members, five runs for each column, none wrong.

By a relay, no local network, tailcat and iroh both (before and 26.9: tailcat alone):

| What | 26.9 | Before | Now, our app as the guest | Now, our bot |
|---|---|---|---|---|
| A is alone with the guest, just after the share | 58 | 60 | 0.0 | 0.0 |
| B, C opened, still locked, A there: they know the guest | 4.1 | 0.05 | 0.12, 0.13 | 0.12, 0.15 |
| A closed. What the guest saves is with B and C, both locked | 51, 55 | 59 | 0.0 | 0.01, 0.03 |
| B and C unlocked: the guest is with both | 51, 111 | 58 | 2.1, 2.3 | 1.3, 1.3 |
| and its save is in the vault | not in 75 | 58 | 2.1, 2.3 | 1.3, 1.3 |
| A change made on B is with the guest | 0.07 | 0.36 | 0.36, 0.36 | not timed |
| B alone is open: a code that the guest asks for is asked about there | not seen ¹ | – | 0.02, 0.02 | 0.01, 0.01 |
| from the owner's Share to the code being there | | – | 0.11, 0.11 | 0.07, 0.07 |

¹ In one run of 26.9 the ask did not show within 75 s. That may be my driver of 26.9 and not the app; I did not find out.

On one local network: with both after the unlock 0.4 s, 0.6 at most (our bot 1.5, 1.7); 26.9 5.1 in one run; before 1.4.

With only iroh's relay the times are those of tailcat's (one run each). With packets let through between the devices ("direct") as well (two runs, an earlier build). With automatic ways and iroh's direct way switched off, as release builds have them: the same, 4 s by a relay and 0.3 on a local network with the build of that hour (one run each).

Over the real internet, four machines in three places, each step once (the traveller's): the guest is with B 1.2 s after B is there, its save on B in 0.3 s. 26.9 on the same machines: 36 s, and not within 75 s.

A 3 MB file shared with the guest: 0.2 s by a relay in the lab, where nothing limits the line. Over the public relays 64 s at first, since it went by iroh's public relay, which gives 50 KB a second; 1.6 s since networking lets tailcat's relay go first (one run of each).

## Mixed with 26.9

One or two of our devices beside one or two of 26.9 in one vault, our guest: all steps good, 2 s at most but for what 26.9 needs to learn of the guest (4 s). One run of each mix. A guest on 26.9 with our devices still waits its minute by a relay (56 to 58 s), since a guest dials and is never dialled, and its rounds are 26.9's own. Upgrade's scripts: many changes between ours and 26.7, and 26.9, 10 good and none wrong each; a share between two persons both ways with 26.9, 22 good and none wrong.

## What was wrong, and is mended

Each has a test that fails without it.

1. A device or an address that became known after a round's first dial waited for the next round, up to a minute. It is dialled at once.
2. What was saved on a locked device waited for the round. It goes at once.
3. What a guest saved while it had a session with an open device did not go at all until that session ended.
4. A device that took another's place was not found by the guest. It is, after the guest's next look-up, which is when it opens the new list: 1.7 s after it, our bot 0.5. (26.9: not in 90 s.) One that is added after the share is found in the same way and as fast.
5. A device that had moved to another relay was not found where the guest met only locked ones. They say now where the devices are, as the protocol has it.
6. A guest dials when it matters: at each use, when its window comes to the front, and while it waits for an answer.
7. A share that the owner had ended came back when another device took in an older save of the guest's. Ended stays ended. Shared again, it is there in 0.4 s.
8. A guest's change of a login that the device did not know yet came in as a new login, and the owner was not asked. It waits for the login now, and then asks. So does a guest's deletion, and a bot's new password, whichever device hears of it first and in whatever order the parts of the vault's log come.
9. Our bot had the local network from a file alone. It uses the app's own road now: local network, tailcat and iroh, with keys of its own. Without debug data its program is 7.9 MB, 6.6 without iroh; it was 4.4.

## Removed while away

The guest is removed on B while A is off and has not heard of it. It then meets A alone, and later A with C: it got nothing that was changed since. Runs: our app 3, our bot 3, 26.9's app 1, 26.9's bot 1. For a bot this is looked at on its disk, with a change before the removal that must arrive there. Walks did 15 removals under cuts, without a fault.

A guest that was away is told when it comes, by any of the owner's devices that runs this version, locked or open, within ninety days: each of them keeps the id of the last eight that were removed and the key that each proves itself by, no name and nothing else. The guest then deletes what was shared and says so, and is a stranger from then on. Seen once each with our app, our bot, 26.9's app and 26.9's bot as the guest, all told by C while it was locked. An owner's device on 26.9 tells nobody, as before. Nobody can make a guest delete anything: one with a changed app keeps what it has, so the question before a removal still says to change the passwords.

## What an idle guest costs

All three of the owner's devices are off and nobody uses the guest. Bytes in both directions, by a relay, both libraries:

| | First minute | To the tenth | After the tenth, each minute |
|---|---|---|---|
| dialling when it matters, both libraries each time | 323 KB | 177 KB a minute | 62 KB |
| now: after the first minute one library at a time | 304 KB | 85 KB a minute | 18 to 46 KB, 30 on average |

In all 126 dials in 16 minutes. Before this work it was 25 KB a minute all along, by tailcat alone. An app in the background dials nothing. A dial to a device that is off costs some 8 KB by tailcat and 12 by iroh, since each makes its own connection to the relay.

## Our bot beside the original

`harness-agent-net/scripts/suite.sh` runs both against the same scripted owner. 32 of 45 scenarios are the same line for line, all of saving, asking, codes, files and removal among them. The others:

- Seven joins that fail or meet odd hosts. The app's road looks longer for the host of a code and says so in fewer words ("no hub found" where the original has "Connection refused" or "hub did not answer").
- Two or three where ours makes one or two connections more in which nothing is said; which ones changes from run to run.
- "one of several hosts": it asks all at once, the original one after the other.
- Two with damaged files and keys, where the original ends with an exception of Java's and ours says what is damaged, or goes on.

The first version of this did not pass: what it saved during a session stayed until the session ended. The suite found it.

## Not run

- Phones, the Mac and Windows; sleep and a change of network in the middle of it.
- Vaults on two devices more than once each.
- A guest with memberships from two owners: by reading, the app holds one, and refuses a second owner's code.
- A guest that was away for days. The longest here was minutes.
- A bot's request for logins with whole apps. The suite above has it with a scripted owner.
- The bot's file as `build-linux.sh` makes it, and the Mac's build of it.
