# One link over every way: the design

Decision 96. A proposal; nothing of it is built. An experiment, and no cryptographer has read it.

**Today.** The road races tailcat, iroh and the local network and keeps the first that connects until it ends. The app holds one session for each device; a second one of the same device is closed, or
takes the first one's place, in the released app as in ours (`UnlockedDevice.attachLink` closes the old link). So **the released app does not bear two**, and gets exactly today's link. Both pass over
sealed messages whose name they do not know.

**Where it sits.** In `Channel` (`blood/ui_app/core/link.blood`), between the app's messages and the sealing: a package of its own, `blood/net/ways`, that opens no socket and reads no clock, as our TCP.
The app above sees one channel; the road below gives it several connections. Every way keeps its own library's security and, on it, its own sealed session by today's handshake.

**1. Which ways are one link.** On an open session each side that knows the layer says, sealed, `ways` with a number drawn at random for this link. A side that never says it gets today's link. After both
have said it, the one that dialled dials the others. On each new connection the whole handshake of today runs, pinned as today; then its first sealed word is `way_join` with that number instead of
`sync_hello`. It joins only if the identity proven there is the link's own and the number is right; else it ends. No new key, no new primitive.

**2. Nothing lost, doubled or out of order.** From then on each message has a number before it, and the highest number got in order from the other side, both inside the sealed part (its first byte is 1;
of today's it is always 0). The sender keeps what is not acknowledged, at most 8 MB, then it waits; it seals a message anew, with that way's own session, for each way it goes by. The receiver hands on
in order and once, and drops what it has. A message cut off with its way goes whole on another.

**3. The best way.** First by kind: local network, direct, relay. Within a kind by the time there and back, measured from the acknowledgements; while much is sent, by bytes acknowledged a second. A way of a
better kind takes over once it has answered three times in a row; one of the same kind if it is a fifth and 10 ms quicker over 3 s; none within 5 s of the last change, but for a way that is dead.

**4. A dead way.** A message without an acknowledgement for four times the usual time (300 ms at least, 1 s at most) goes by the next way as well, at once, and new ones follow it. The first way is not
ended: it gets a question every second, and after 10 s without an answer it is, and is dialled again after 2, 3, 3 s. The link itself ends when it was without any way for 50 s, as today.

**5. At rest.** The best way and one more that stands but carries nothing: with a question every 20 s on the first, as today, and one a minute on the second. Without the second, a way that dies means a
dial first, some 8 round trips by a relay: more than the second that is the goal. In the background all end, as today. What the second costs an iPhone's battery is to be measured; if it is too much:
one way at rest there, and the second from the first use on.

**What a person sees**, by any single fault: a message on its way is late by 0.3 to 1 s. At rest nothing. If both die at once: a new dial.

**Steps**, each landing alone: (a) `ways` and its simulator, with loss, cuts, stalls and a second way, by the million; (b) two ways in the app, the second joined, the better one taken between messages; (c) dead
ways; (d) in mid-transfer, which is (c) with much under way: messages are 1 MB at most; (e) iroh's direct way as one more. The QR sessions stay as they are until then: they are short.

**For the owner.** (1) Two messages (`ways`, `way_join`) and a number before each message, between devices that both know them: a new part of the protocol. (2) What is not acknowledged is kept unsealed in memory, up
to 8 MB, and wiped when it is: today it is sealed as soon as it is written. Kept sealed instead it could not go by another way without sealing twice; that is possible, at twice the processor time. (3) A second
connection at rest.

**Not solved by it:** a released app on the other side stays on the way that won. There the road could prefer tailcat for a moment when both are about to connect; that is a wait for everyone, so I would not.
