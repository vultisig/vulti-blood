# One link over every way: the design

Decision 96, agreed by the coordinator with three conditions, which are worked in below. Step (a) is built, `blood/net/ways`; nothing uses it yet. An experiment, and no cryptographer has read it.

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
