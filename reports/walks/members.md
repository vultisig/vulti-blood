# Walks with another person's device

1 January 2027. Two and three whole apps of one person, with one vault, and one app of another person, e, with whom they share by a code. tailcat and iroh both on, each device steered by lot while the ways between them are cut by lot, e's too. `vulti-wip/members` at faa7ba60d. All on one machine: each app in a network of its own, both relays there too, 100 ms there and back. Test vaults alone.

`checks/walks/ways/members.py` runs it, with the cuts of `ways.py`. Each owner device also turns single logins' sharing on and off. e saves logins for the owner, changes logins that are shared with it, quits, is killed and starts again. Then one owner device removes e, while the others are off, locked or open, and e is there, off or cut off.

What is held against a model, at each step of e's and at the end:

- e finds a password only if that login was shared while it had that password.
- At the end e finds every shared login with its last password, and no other.
- What e saved is in the vault once. A change of e's to one of the owner's logins waits for the owner, once.
- After the removal nothing that a device saves comes to e, once that device knows of it. Nothing that e saves comes into the vault, once all devices know. An e that was connected is empty.

## Result

| | Walks | Minutes | Cuts | Logins saved by the owner, by e | Changes by e | Shares given, ended | Times e was looked through | Faults |
|---|---|---|---|---|---|---|---|---|
| Two owner devices | 8 | 14 | 112 | 166, 157 | 27 | 85, 70 | 315 | 0 |
| Three owner devices | 8 | 19 | 156 | 231, 157 | 34 | 139, 100 | 324 | 0 |

At the end e had all of it and no more at most 0.2 s after the owner's devices were the same. Fifteen removals: e connected 7 times, off 4, cut off 4; the other owner devices, 22 in all, off 6 times, locked 11, open 5; in 3 of them the others were alone with e for a while before they met the one that removed it. Nothing of what was saved after them came to e; 7 saves of e's, made once all knew, stayed out; all 7 that were connected were empty. In the sixteenth walk my script stopped at the removal, over a button that was not there yet. All owner devices knew at most 1.0 s after all were open.

How soon, with nothing cut, two owner devices, one or two tries of each: a login given, changed or ended is so for e within 0.5 s; a login that e saves is in the open vault after 0.45 s.

## Whether the walks find a fault

- A copy in which an owner device goes on sharing with a removed e: found in 3 of 3 walks where e was connected. Where e was off or cut off at the removal, that copy was quiet: it takes a removal with e connected to see it.
- Main before the members' mend, where a save of e's waited as long as e had a session: found, in the first of 3 walks; the other two were quiet.
- A copy in which what e saved is not shared with it: found in 3 of 3 walks.
- A copy in which a locked owner device says that it took a save of e's and drops one in three: not found in 3 walks. e keeps what it saved until the vault has shown it, and brings it again.

## Not covered

An agent in e's place, e with a vault of its own, two other persons, files and other kinds shared, everything shared at once, a member with a choice of its own, the owner's answer to a change that waits, phones, real relays, a released app on either side. e changes only logins that the owner made.
