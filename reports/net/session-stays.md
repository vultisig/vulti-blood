# A session that stays through Unlock and Lock: the page before the code

Decision 98. Rule 6 is built; the rest waits. An experiment, and no cryptographer has read it. No key, seal, nonce or handshake changes; it adds two messages inside the sealed session.

**Why.** Opening the app and seeing what the other devices have took 1,380 ms after the list was there (two apps, 1,000 logins, one change behind, 100 ms there and back, iroh's
relay; median of 6). The device had a session, or half of one, before the person was through with Unlock. The unlock ended it, and a dial, a handshake and three messages began
from nothing: at the least 3.5 ways there and back. With the session kept it is one.

## 1. Who does it

Each side says `"stays":1` in its `hello` or `finish`, beside `raw`, `pack` and `sketch`. Only when both said so does anything on this page hold for that session. A released app
says nothing of it, is never sent either message, and gets today's behaviour to the letter: the session ends at Unlock and at Lock, and is dialled again.

It holds for sessions of automatic sync between two devices of one vault. Not for a member's session, a code's (QR), or a watch's.

## 2. The two messages

| Message | Fields | Said by |
|---|---|---|
| `now_open` | `n`, `mark`, `device`, `sketch`, `files_v1`, and the addresses as in a link's first word | the device whose vault was opened, once, in the turn that shows its list |
| `now_locked` | `n`, and all fields of a `device_hello` | the device that locked, once, when the vault is closed |

`n` counts this side's turns in this session, from 1. `mark` and `device` are what `sync_hello` says today. `sketch` is the one a link begins with.

## 3. What each side is afterwards

A session has no state but what the two sides last said of themselves.

| This side | The other | It is |
|---|---|---|
| open | open | a link |
| open | locked | open, serving a locked one |
| locked | open | locked, served |
| locked | locked | two locked ones |

- **`now_open` comes, this side is open.** The session becomes a link: the answer to a sketch as today (`delta`, `fp`), and this side's own sketch. The change is there after one way
  there and back.
- **`now_open` comes, this side is locked.** It answers with the fields of a `device_hello`, and is served.
- **`now_locked` comes.** An open side serves it from those fields, as after a `device_hello`; a locked one goes on as two locked ones do.
- **Both at once.** Each says its own and takes the other's when it comes. Two `now_open` that cross make one link, and each sketch is answered. A `device_hello` that answers an older
  `n` than the last one said is passed over.

## 4. The rules

1. **Asked again before the first byte.** At its own Unlock a device looks for the session's proven identity in the list of the vault that is now open, and at the number it goes by there.
   Not in it, or another number: the session ends as today. The side that gets `now_open` or `now_locked` does the same with its list as it is then, and with `mark`. If that does
   not hold it answers `sync_none` and ends the session.
2. **What waits is wiped first.** Before `now_locked` and before `now_open` this side's two queues are emptied and wiped: what waited was said by what it is no longer. What a person
   waits for is asked anew by whoever still wants it.
3. **Nothing is carried over.** What was noted of the other side in the old state (its summary, its sketch, what it was sent, its key and `seq`, files asked for and half come) is
   dropped on both sides, and said anew in the new one. No old word counts for more than it did.
4. **What was on its way.** A message of the old state that arrives after the turn is passed over, unless both states know it: `records`, `blob_have`, `blob_want`, `ping`, `bye`,
   and what a person waits for.
5. **The numbering goes on.** The session's keys and the count of its frames are the same before and after. No frame is sealed twice and none is left out.
6. **A session half begun.** Unlock does not end a handshake that is under way. `sync_hello` says what this side is at the moment it goes. If it had gone already and the
   other side knows this page, `now_open` follows; if not, the session ends as today.
7. **A device that is taken out of the vault** gets nothing more: rule 1 at each turn, and what waits is asked about again before it goes, as today.
8. **Lock is as quick as it was.** The vault's keys go first; `now_locked` is made from what lies beside the vault, and nothing of Lock waits for it.

9. **What comes is heard as a locked device from the moment of Lock**, and not from when the vault is closed: a save can be out for ten seconds, and nothing is served in between.
   Only `now_locked` itself waits for the end of it. What comes meanwhile falls under rule 4.
10. **A session does not live for ever.** Unlock and Lock gave it new keys several times a day. When its handshake is more than 12 hours old by this side's clock it is ended and
    dialled anew, at a moment when nothing is on its way, and never because of an Unlock or a Lock.
11. **A vault with new keys or other devices** since the session began: rule 1 asks the list and all that `sync_hello` compares.
12. **A `now_open` or `now_locked` whose `n` does not go up** ends the session.
13. **What each side heard is said again under the seal.** The first sealed word of each has the flags that it read in the other's `hello` or `finish`. If they are not what was said, the
    session ends: nobody in between takes a flag away unseen. Only if a released app passes the field over; else between two of ours alone.

## 5. What goes when

| What the person does | What goes over a session that stands | When |
|---|---|---|
| starts the app, types, chooses a picture | what a locked device says today | by today's clock |
| opens the vault | `now_open`, once | in the turn that shows the list |
| locks the vault | `now_locked`, once | when it is closed |
| ends the app, or it goes to the background | `bye`, as today | |

No other thing a person does sends anything of this page. No dial, no handshake and no end of a session comes of Unlock or Lock. The next look of the clocks (20 s for `ping`, 5 s for what is new) is not moved by them.

## 6. What it should give, to be measured

From the list to in step with one change behind: one way there and back and the two devices' own work, some 200 ms where it is 1,380 now. With no session standing, as on a phone
that was just woken, the dial stays: 723 by iroh with what is built beside this (6 runs).

## 7. The tests

- Every row of 3 and of 5, and every other way in and out of the app, on two devices in one program, with the frames counted on the wire: kind, number, and the turn they go in.
- A save that is still out when the vault is locked; and that nothing waits in either queue, nor a file half sent, behind `now_locked`.
- Both at once, and an Unlock while each message of the handshake is on its way.
- A side without `stays`: what goes is byte for byte in kind and order what goes today.
- The device removed, another number, another `mark`: the end, and nothing after it.
- Random turns of both sides by the ten thousand: both have the same log at the end, and nothing that waited goes after a turn.
- A released app on the other side: the upgrade session's long script, both ways.
- Broken copies for each rule of 4.
