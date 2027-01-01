# Iroh, measured against the released app's and improved

Ours is `blood/net/iroh`; the other is the released app's library (vulti-net with iroh 1.7.0), driven by the same program over the same relay:
`checks/net/iroh/climb` (`here.sh` on one machine, `rig.sh` on the rented ones, `table.py`). Two machines, Toronto and Amsterdam, our own
iroh-relay in London, test keys. "released" is the released library by the relay alone, "released, free" the same where it may go direct.
Medians, and the worst behind the stroke.

## Where it stood (2026-12-31)

| | ours | released | released, free |
|---|---|---|---|
| start to linked, ms (20) | 528 / 545 | 863 / 881 | 862 / 898 |
| dial, ms (20) | 97 / 110 | 101 / 114 | 101 / 111 |
| first answer, ms (20) | 96 / 102 | 105 / 123 | 106 / 117 |
| 100 bytes there and back, ms (20) | 96 / 101 | 97 / 119 | 98 / 114 |
| 1 MB down, ms (20) | 227 / 447 | 244 / 478 | 228 / 439 |
| 16 MB down, up, ms (5) | 954 / 994, 782 / 1028 | 1497 / 1642, 1520 / 1842 | 1331 / 1362, 1328 / 1338 |
| 20 s without a pause, MB/s (3) | 23.1 / 18.0 | 10.6 / 10.1 | 12.6 / 12.5 |
| both ends in ONE place, the relay 86 ms away: 1000 bytes there and back, ms (20) | 173 / 183 | 173 / 179 | **0.55 / 0.91** |
| the same, 16 MB down, ms (5) | 1339 / 1630 | 2670 / 3102 | **132 / 154** |

So by relay ours is level or ahead. What it lacks is the direct way (decision 95).

## Rounds

| | what | before | after | kept |
|---|---|---|---|---|
| 1 | the sender's processor time. Half of it was one copy: each look into the app's queues copied them, 512 KB, some 90 bytes for each byte sent. `let .Some((lease, q)) = take()` copies in Blood 0.0.27 (35 us for 1 MB); taken apart after, by `move`, it does not (17 ns) | 20.8 ms per MB (released: 27.1) | 13.0; speed, start, dial and memory as they were | yes |
| 2 | many packets in one message to the relay, as the released client sends them (iroh-relay's ClientToRelayDatagramBatch, up to 16 at once); ours only read such messages before. 20 s became 12 s here, three each, medians | 22.3 MB/s; sender 11.1, receiver 21.8 ms per MB; 1.157 bytes on the wire for each | 35.3 MB/s; 4.7, 11.9; 1.045. To the released receiver 11.5 for 10.8 MB/s: there its own window is the limit | yes |
| 3 | a relay that a connection waits for is dialled every 2 s, not at pauses that grow to 16 s and more | the relay dead for 15 s: 32 s without an answer, 1.5 links used up | 17.5 s, and the link stays; four runs each | yes |

## The direct way (decision 95; off in the app until the fuzzer and the page for a cryptographer are through)

As iroh 1.7.0 has it: several paths in one connection, addresses told inside it, questions from both sides at once so that the routers let them through, the relay kept as the second path. The two machines again, each behind a router of its own that drops what
nobody asked for. Medians of 3 rounds, 6 or 9 values; "old" is the released library, dialler first.

| | ours, ours | ours, old | old, ours | old, old |
|---|---|---|---|---|
| goes direct | yes | yes | yes | yes |
| start to linked, ms | 526 | 528 | 879 | 871 |
| 100 bytes there and back, ms | 92 | 92 | 92 | 93 |
| 1 MB down, ms | 231 | 256 | 231 | 257 |
| 1 MB up, ms | 230 | 232 | 260 | 266 |
| 10 s without a pause, MB/s | 61 | 59 | 12.5 | 12.5 |
| processor of the receiver, of the sender, ms per MB | 9.7, 5.9 | 9.7, 10.9 | 20.8, 7.9 | 23.4, 15.1 |
| memory of the receiver, MB | 35 | 35 | 30 | 29 |

To an old receiver its own window is the limit. How it came there: with the system's room for a socket ours lost what came in a burst (7 MB now, as there); many datagrams go to the system in one call; and the room for what waits to be sent grew with the relay's
window instead of the path's that carried the data, so that 11 MB/s were the end.

When something breaks, the longest time without an answer in seconds (two runs each, 100 bytes over and over):

| | ours, ours | ours, old | old, ours | old, old |
|---|---|---|---|---|
| the dialler gets another address | 0.98, 1.06 | 1.10, 1.12 | 0.78, 0.81 | 1.16, 1.19 |
| nothing but the relay gets through any more | 0.52, 0.59 | 15.5, 15.6 | 15.5 | 15.7 |
| the relay dies for 15 s | 0.12 | 0.12 | | |
| no network for 30 s | 33 | 38 | 35 | 32 |

The first was 22 to 35 s at first, by a fault of ours: what one path had acknowledged was taken for another's, which then held all that came for known. The second waits, with an old app, until that one has given the dead path up after 15 seconds; ours says now that it
is dead (not measured with an old one yet).

In the app itself (Linux, both on one machine, iroh alone, its relays 50 ms away), a code asked for at the locked device's browser stands on the other device after 22 to 70 ms directly and 127 to 139 ms by the relay, six asks each.


## Two devices whose home relays change (decision 97)

An address names one relay, the device's home when it was told. If both had another home since, each dialled where the other no longer was, for ever. Now:

- A dial without an answer after 0.7 s asks for the same key at the other relays of the map; the first answer counts. On the wire it is a dial like any other, so a released app is found too. Where a device was found is tried at once the next time. A device that is
  not there at all is looked for again after 1, 5 and 15 minutes; a start, a wake, another network and another home begin anew, so that one of the two always looks.
- A relay that is away for 3 s though something hangs on it has the others asked. If they answer, the home is chosen anew then (after 20 s before) and what hung on the dead one ends, instead of 30 s later. If none answers it is the network, and the links wait.
- `also_at`: a node stays reachable at two more relays, for the road to say which.

`checks/net/iroh/app/moved.py`: two whole apps (Linux, landing-20 with this, iroh alone, relays only), each with a relay of its own near it, the old homes always different; until a login saved on one is on the other, in seconds.

| what changed, and how | linked again | median | worst | before |
|---|---|---|---|---|
| one, over a restart | 24 of 24 | 3.9 | 5.1 | 8 of 8, 4.5 |
| both, over a restart | 12 of 12 | 3.1 | 5.1 | **0 of 4** |
| one, asleep for 9 s | 24 of 24 | 1.3 | 2.1 | |
| both, asleep | 12 of 12 | 1.5 | 2.4 | |
| one, awake: its relay is cut off, nobody tells the app | 24 of 24 | 0.8 | 7.1 | |
| both, awake | 12 of 12 | 6.6 | 7.8 | |

108 of 108. Over a restart most of the time is the app's own start and opening. The library alone: 24 of 24 at a wrong relay, ours and the released, 0.72 s at worst.
Not covered: a relay outside the map, or a device whose map is another; the web page's node, which has its own code; phones.

## The network is back, and another address

Two whole apps, iroh alone, its relay 50 ms away each way, every connection cut for 30 s (`checks/net/two/faults.py` of vulti-wip/two-machines); milliseconds from the moment the way was there again:

| | before (reports/net/faults.md, and one round of 4440) | now, 20 rounds |
|---|---|---|
| a login saved, to seen on the other | 6,639 to 38,233; 5,365 | median 1,886, worst 2,626; 18 of 20 under 2 s |
| a code asked for, to shown | 2,088 to 2,299; 2,490 | median 978, worst 2,682; 15 of 20 under 2 s |

What it was: once the link had ended nothing "waited" for the relay any more, so the pause between two dials of it grew to 16 s and more; the road dialled a device once a minute; and nobody told the road that the network was back. Now the home relay is dialled
every 0.25 to 0.5 s in the first minute and every 1 to 2 s for ten; the library rings when it is back; the road dials at once, one of the two first, and for two minutes after a loss never waits more than 2 s after a dial has ended. A dial that gets no answer
itself still lasts up to 10 s, but it goes on by itself when the relay is there again.

Another address and nobody tells the app (two homes on one machine, the library alone, by the relay): 15.5 s of silence before, 0.54 to 0.56 now, three runs each: the machine's own addresses are looked at once a second while there is a connection.

A round in between was worse, 31 s for one ask: the device that goes second had dropped its dial, and a locked device asks only by one that it began. Taken back.
Not run then: the rented machines, phones, tailcat beside it. The first came next.

### On the rented machines, and what it showed

The traveller's four travels with two whole apps there (1741e7341, one device moves, about 180 ms to the relay and back), seconds until the first login came that was saved after the change; every one of 130 came in each:

| | four travels | 4443 |
|---|---|---|
| another address | 1.8, 3.1, 2.6, 2.7 | 14.9 |
| the relay again, from its return | 1.9, 4.8, 5.2, 7.1 | 22.2 |
| the network again, from its return | 1.8, 8.3, 7.0, 6.0 | 36.3 |
| home again | 2.2, 2.8, 2.2, 2.1 | 6.3 |

The packets of the 8.3: linked after 1.7 s, and then one packet more each round trip for 5 s. The dial's first packet had left 0.1 s before the other was back at its relay, which dropped it; our engine took that for a full way and left slow start with it.
Such a first packet no longer counts (RFC 9002, 7.4). Here, with one of the two cut off for 30 s and 180 ms to the relay and back, 6 rounds: a login saved 2.2 to 2.9 s after the return, a code asked for 1.9 to 2.3. About 2.2 is what the round trips alone
take. The travels again with this: not run yet. In one of the slow ones nobody dialled for 1.3 s, and why is not known.

### With the direct way: all relays gone for 10 s

Only in test builds. The first data after the relays were back waited 11.4 to 12.2 s in 14 of 20 rounds: the relay had dropped it, an answer to something older had made that path's round trip look like seconds, so its own next probe was as far off, and the
direct path, open by then, knew nothing of it. What a path that no longer carries has no answer to now goes again by the one that does, after 0.5 s or three round trips: 30 of 30 under 2.0 s. Without the direct way 25 of 25 within 0.5 s, before and after.

### A relay for the pair (decision 97), what the library has for it

Only in test builds, and nothing calls it yet. Two devices whose home relay is far may have one that is near to both. The one that was dialled stays there too (`also_at`, and `stays_at` says when it is), and the dialler opens a second path by it in the
same connection (`also_by`): no second handshake, and nothing to carry over. Each side sends by the nearer one, by a fifth and 20 ms at least, and a direct way before both. On one machine (`app.py pair`, one relay 80 ms farther there and back): both change
over, 1 MB each way; the near relay cut: on by the far one with nothing lost; back: used again; the far one, by which it began, cut: the link stays; a released app at the other end: nothing changes. Not run: two machines, the app.

### A device that is being added (`kin`)

Only in test builds. A new device is in nobody's list, so its connection stayed with the relay, and a vault of 7 to 8 MB came by 50 KB a second. Once the app's own session has proved who is there, `kin` says it for that one connection, and what is on its way goes directly. On one machine, by a real
relay that takes 50 KB a second of each client, 80 ms there and back (`app.py kin`): about 0.4 s from the word of both sides to the direct way when it is said 0.3 s into the transfer, and all 7 MB each way there 0.8 s after the word. Said later it takes longer, for each side's addresses go by the relay behind all
that waits there: 1.3 s after 1 s, 4.3 s after 8 s of full load both ways. So it is to be said before the megabytes begin. Not run: two machines, two networks with routers between them, the app.

### Where are we seen: two relays are asked

Only in test builds. Behind a router a direct way needs the address that the router shows, and a relay says which it is. We asked the home relay alone, gave up after 5 s and asked again after a minute. On the rented machines a public relay answered 30 s after the question, six runs of six, and then to nobody: the picture of a
new vault took 143 s. Now the home and the nearest other are asked at once, the rest of the map (five at most) after 1 s without an answer, the first answer counts, for IPv4 and IPv6 each, and a late one counts for 40 s. And an address that comes while the last look is less than 0.1 s old is no longer left lying for up to a second. Two
devices behind a router each, on one machine (`nat.py`), from the dial to the direct way:

| | before | now |
|---|---|---|
| all relays answer | 0.3 s | 0.2 s |
| the home doesn't | not in 3 s | 0.3 s |
| nor the next one | not run | 1.3 s |
| none for 6 s | not in 10 s | 7.2 s |

Not run: the rented machines and public relays with this.

### Nobody lets them in: knocking ever more seldom

Only in test builds. While there was no direct way each side asked every address of the other nine times in every 5 s, 1200 bytes each, for as long as the connection stood: some 4.3 KB/s, seen on the rented machines. Now it looks again after 5, 10, 20 and 40 s and then once a minute, and at once when either side has a new address, the network
changes or a direct way is lost; the released iroh looks once when something is new and then once a minute. And the questions are as small as its own (64 bytes with their headers and not 1228); the path that is opened after an answer is still asked with 1200. Two devices behind a router each that lets nothing in (`nat.py`): in 70 s 72 packets of each side and not 250, 4.6 KB and not 307; then
18 packets a minute. Let in again after 70 s: directly after 6 s here (1 s before); a minute at the worst.
