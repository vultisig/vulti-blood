# One link over every way: the design

Decision 96, agreed by the coordinator with three conditions, which are worked in below. Steps (a) and (b) are built: `blood/net/ways`, and `blood/ui_app/core/lanes.blood` in the app. On in test builds, off in release builds (`build_kind.WAYS`), where the build stops if it is on. An experiment, and no cryptographer has read it.

**Today.** The road races tailcat, iroh and the local network and keeps the first that connects until it ends. The app holds one session for each device; a second one of the same device is closed, or
takes the first one's place, in the released app as in ours (`UnlockedDevice.attachLink` closes the old link). So **the released app does not bear two**, and gets exactly today's link. Both pass over
sealed messages whose name they do not know.

**Where it sits.** In `Channel` (`blood/ui_app/core/link.blood`), between the app's messages and the sealing: a package of its own, `blood/net/ways`, that opens no socket and reads no clock, as our TCP.
The app above sees one channel; the road below gives it several connections. Every way keeps its own library's security and, on it, its own sealed session by today's handshake.

**1. Which ways are one link.** On an open session each side that knows the layer says, sealed, `ways` with eight bytes drawn at random for this link; the link's name is the dialling side's eight and then
the other's. A side that never says it gets today's link. After both have said it, the one that dialled dials the others. On each new connection the whole handshake of today runs, pinned as today; then its
first sealed word is `way_join` with that name instead of `sync_hello`. It joins only if the identity proven there is the link's own and the name is right; else it ends. No new key, no new primitive.

**2. Nothing lost, doubled or out of order.** From then on each message has a number, and beside it the highest number got from the other side. Every way is given an unbroken run of the messages, from the
first that the other side may lack. So what comes is the next one or one that was there already, the taker keeps nothing, and a change of way is no more than this: the new way gets what it did not have yet.
Each frame is sealed when it goes, by that way's own session, in the order in which it goes: no way ever has a gap in its numbers.

*What is kept.* Of messages that are not acknowledged at most 1 MB, unsealed, and none longer than 30 s; each is wiped when it is acknowledged, taken back, too old, at a lock and at the link's end.
Larger things (a file, a first sync) are not kept: the caller is asked for that piece again. If one is needed that is no longer there, the link ends, and the app begins anew as today. 1 MB for each time
there and back is 92 Mbit/s at 91 ms: 16 MB of kept messages take 1.5 s there and not 0.54. What is read again may have 8 MB under way.

*Taken back.* An ask that was answered or is over is wiped, and its number goes with nothing in it: no way sends it any more.

*The bytes*, inside the sealed part of a frame, where today's first byte is always `{`:

| at | what |
|---|---|
| 0 | 1, the version |
| 1 | 1 a message, 2 nothing (a number that is over), 3 heard, 4 a question, 5 its answer |
| 2 to 17 | the link's name: a frame of another link is refused, and its way ended |
| 18 to 25 | the number, from 1, the highest byte first; the question's in 4 and 5; 0 in 3 |
| 26 to 33 | the highest number got in order |
| 34 | the message, 1 to 700,000 bytes; none but in 1 |

**3. The best way.** First by kind: local network, direct, relay. Within a kind by the time there and back, measured from the acknowledgements. A way of a
better kind takes over once it has answered three times in a row; one of the same kind if it is a fifth and 10 ms quicker over 3 s; none within 5 s of the last change, but for a way that is dead.

**4. A dead way.** Something without an answer for four times the usual time (0.3 s at least, 0.75 at most), while the lower part got no byte through either, makes a way late: all that is not acknowledged
goes by the next one at once. The late way is not ended: a question is open there, and with its answer it is good again. After 10 s without one it is given up. A way that cannot say what it got through
is given the time that so many bytes usually take there. The link itself ends when it was without any way for 50 s, as today.

**5. At rest.** On a Mac, on Windows and on Linux, while the window is in front, the best way and one more that stands but carries nothing: a question every 20 s on the first, as today, and one a minute on
the second. On a phone, until its cost is measured, one way: the next is known, and dialled when the first is late; the goal there is 1 s. In the background all end, as today.

**What a person sees**, by any single fault: a message on its way is late by 0.3 to 1 s. At rest nothing. If both die at once: a new dial.

**Steps**, each landing alone: (a) `ways` and its simulator, with loss, cuts, stalls and a second way, by the million; (b) two ways in the app, the second joined, the better one taken between messages; (c) dead
ways; (d) in mid-transfer, which is (c) with much under way: messages are 1 MB at most; (e) iroh's direct way as one more. The QR sessions stay as they are until then: they are short.

**What step (a) was tried with** (`checks/net/ways`). Two links over a network of its own, whose ways are cut, stand still both ways or one, lose, slow down and come back, each side hearing of it at another
time: 25,400 worlds, 12.6 million messages, 260,000 faults: none lost but those taken back, none twice, none out of order, never more than 1 MB kept; one link in 25,400 ended because a message had been kept
its 30 s. 7.3 million hostile frames: no trap, no bound passed. 17 copies broken on purpose, each caught.
With one fault at a time and a second way ready, 119 of 1.2 million messages were more than 1.5 s late, the longest 2.3 s, all behind much that was under way on a way that cannot say what it got through;
where every way says it, none, and the longest 1.3 s. So tailcat, iroh and the local network should each say it (iroh's `rate` and `waiting`). With one way at rest: up to 2.7 s, which is the simulator's
dial of 0.2 to 1.7 s and not a measurement. All of this is a model; the rig comes with step (b), and there a removal, a share and a merge by name.

**Not solved by it:** a released app on the other side stays on the way that won. There the road could prefer tailcat for a moment when both are about to connect; that is a wait for everyone, so I would not.

## Step (b), as it stands on 2027-01-01

Two whole apps, both libraries on, seconds until what was saved after the change is on the other device. "Before" is build 4443 with both on, three travels on the rig; the first column of "now" is the first
head (7d15d8e0) on the same rig, the second a later one on one machine.

| | before | now, rig | now, one machine |
|---|---|---|---|
| the relays cut for 30 s | 34 to 52 | 0.3 | 0.05 to 0.1, with the direct ways whole |
| another address | 15 to 17 | 1.4 to 5.1 | |
| UDP blocked | 0.5 to 1.0 | 1.3 to 3.0 | 0.51 to 0.64 |
| no network for 30 s, from its return | 13 to 35 | 4.4 to 34.8 | 0.7 to 1.7, by relays alone |

390 of 390 came on the rig, none twice. What the traces showed, each mended since: one side asked for a link that the other had ended (34.8 s); after an address had changed both ways were one library's, by one
socket, and blocked UDP stopped both; a message is kept for 30 s, and a way that came just after that joined a link which then had to end. The link's line in a test build says each change (`[vulti] link:`).

What goes is sealed by each way's own session, as before; new inside it are `ways` (that this side knows them, and eight random bytes), `way_join` (which link a session joins) and the head of a frame
(`blood/net/ways/frame.blood`). A released app passes over `ways`: 26.6, 26.7, 26.8 and 26.9 were run against it, 0 wrong.

Not done: a phone (it keeps no second way at rest, and its cost is not measured); the share with another person's device over two ways on a real network; files sent by the faster library; the relay for the pair.

# Wherever they are: decision 97

What there is today, read in the code: every device listens at one relay and dials the others; an address names the relay with its host, so it goes on working when the relay is no more in the map, for as long as
that relay runs; a device keeps its relay and leaves it only after three starts and an hour in which it did not answer; new addresses go from device to device inside the sessions, with the time since when.

**1. The local network is a way like the others**, first in kind. Bonjour says who is there; a device of an open link that appears is dialled, does its handshake, joins, and takes over after three answers.
When the Wi-Fi goes, its way is late in 0.3 to 0.75 s and the next has it. A guest network that hides the devices, or shows one and lets nothing through, gives a dial that fails or a way that never answers three times:
it is never chosen. It is tried again when the network changes and once a minute while the window is in front.

**2. The relay for the pair.** Not the one nearest to one of them but the one with the least time from one to the other. Each device measures its times to the relays when it starts, wakes or changes its network or
address, and at most every 30 minutes in use; tailcat's and iroh's are one list. Inside the sealed channel, to a side that knows the layer, it says its five best and the one it stands at (`relays`: which library,
which relay, ms). Both add the two times for each relay that both named, and take the least; at a tie the lower name. If that is a fifth and 20 ms less than the sum for the relay in use, the side that is dialled opens a
listener there as well, says its address in the channel, and the other dials it: one more way, which joins and is taken by the rules above, so the old one is left only after the new one has answered. What was measured on the way
itself counts more than the sum: if the new one is not better in truth, it is not taken, and not tried again for 30 minutes unless a network changed.

**3. Who moves is still found.** The rule: *a device listens at its own relay and wherever a device of its vault last knew it, until that one has said that it has the new address.* It keeps, beside its keys, the
relays it was known at and by whom; `moved` and `moved_got` in the channel, or a session at the new address, end that. At most three listeners at a time: its own, the pair's, the oldest that somebody still
needs. It goes by turns when there are more, 30 s each. There is no end by the calendar: a device that was off for a month is the case it is for. It ends when all have the new address, when the device is taken out of the
vault, or when that relay has been silent for three starts and a day.

*What it costs a phone:* one more connection to a relay while the app is in front, one packet about every minute on it; in the background there is none, as today. To be measured before a phone does it.

| Case | how they meet | how long |
|---|---|---|
| One moved, the other did not | the one that moved dials the other, whose address is right, and says its new one | today already; one dial by a relay, about 0.5 s |
| Both moved while apart | each listens where the other last knew it, too | today not until one of them is dialled at a relay that it kept; with the rule one dial, 0.5 to 1 s, more from another continent |
| One was off for a month, the others moved | they still listen where it knew them; it dials there | as above |
| It moved, and so did they | the same from both sides | as above |
| The old relay is not in the map any more, but runs | the address has its host | as above |
| **The old relay is gone for good** | iroh's address, which is another company's relay, and the local network; a third device of the vault that knows both | 1 to 3 s by iroh |
| **Both libraries' old relays are gone, or iroh is off, both moved, no third device, never on one local network** | **they do not meet** | **only by a new code, or once on one Wi-Fi** |

The last line is the case that needs a person today. It takes the end of a relay of Tailscale's and one of iroh's between two meetings. **It is to be narrowed by a rule without a message** (decided by the coordinator): *when
the relay of an address is dead, whoever dials that address and whoever listens at it both go on at the next relay of the present map*, in an order that follows from the address's own key, so that both sides find the same one
without a word: the relays of the map sorted by a hash of the key and the relay's name, the first that answers. "Dead" is not "I have no network": a relay counts as dead only while at least one other relay answers, and after three tries over a
minute; offline nobody goes anywhere. Both sides have to have the same map; with different ones they may miss each other until they have. A released app does not know the rule. What the relays learn by it: the next relay
sees the key ask for, or be, a device that it had not seen before; both are Tailscale's, or both iroh's company's, so no new party learns of anybody.

**Bounds** (decided): at most three listeners at once on a computer; on a phone a second one only while the app is in front, and not before its cost is measured. The times to relays go to the vault's own devices alone.

*The released app on the other side* gets what needs no message: ours listens where it was last known, and dials the other where that one says it is. It never says that it has the new address; that it dialled the new one is the sign.

**4. For the owner: who learns what.** A relay sees that a key asks for another key, from which address on the internet, when, and how much; not what. That is so today. It grows in three places. (a) A device's key is seen at
up to three relays at a time and not at one, and moving about leaves it known at the old one for longer: Tailscale runs all of tailcat's, so for that company it is not news; for iroh's company the same. (b) Both companies see the same two people
at the same time, as today when both are on. (c) Each device tells the other devices of its own vault its times to relays, from which one can tell the part of the world it is in; a person who is a member of a vault and no device
of it is not told. One who watches a network sees connections to up to three relays. Nothing more is asked of the relays than today, and no place is asked of the system.

**5. The proof.** The fault run with a traveller: Wi-Fi to mobile and back; another country, which is its folder going on on another machine; a night asleep; both at once; each with a login saved, a code asked for and a share
on its way: nothing lost or doubled, and the seconds until in step.

**The order:** step (b) with the local network and two ways; (c); then the relay for the pair and `moved`; then the traveller.

## The network changes while a code is asked for (1 January 2027)

Two whole apps on one machine, a place each; the one that is open gets another network: its old one is gone and swallows all that is still sent to it, the new one has another address, and nobody says a word to the locked one that
asks. Relays and the way between them 50 ms there and back. The ask goes out 0 to 8 s after the change, or the change comes with the card on the screen and Share is pressed 0 to 4 s after it. Seconds from the ask to the card, or from Share to
the code:

| | |
|---|---|
| more than one way (test kind), direct and by relays alone | 22 of 22, worst 0.83 |
| one way alone (the switches as in a release build) | 56 of 56, worst 4.48; asked or answered a second or more after the change, at most 2.0 |

**What the first connection brings from before.** Both sides number what they say once each has heard that the other knows ways. What was said before that was in nobody's count, and a quicker second connection brought later messages before the
last of it, or between the pieces of a long one: "incomplete message", and the session ended. What the link brings waits now until the first connection has brought its first numbered frame; if it ends or stands still before that the link begins anew.

**IPv6 alone, with NAT64,** was read and not run (this machine has no IPv6). Iroh's relays are found by name, so the network's own DNS gives their address in its form. Tailcat's are dialled by the addresses in the relay map, IPv4 and then IPv6, as the Go program does: Tailscale's
have both. A relay of one's own with an IPv4 address alone is reached there only where the system translates (Android, and iOS on mobile data); its name is not asked then. Directly the two meet only where both have IPv6, else by a relay.

**An ask put a good session in doubt.** A session that says nothing for two seconds after an ask is doubted, and the device is dialled beside it. The clock there is of whole seconds, and on a network at home the acknowledgement is there within
some ms: it counted as what came before the ask. So each ask that a person took longer than two seconds to answer cost a new session in place of the good one, with a whole first sync (some 486 KB sent in the lab, two vaults in step). Two apps
on one local network, the other person thinking for 8 s: dials in that time in 5 of 6 asks before, in 0 of 6 now. Where a session has one way alone and nothing acknowledges the card (the switches as in a release build), one dial for such an ask stays.

**For the owner, on the day a release goes directly by iroh.** A device that looks for a direct way asks two relays at once where it is seen, and up to five after a second. Each of them then learns the moment of it, and whoever runs one that
both devices ask could put the two together. That has to be said where relays are explained.
