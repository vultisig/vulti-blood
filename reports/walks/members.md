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

## Everything shared, and files

The program of 27.3 (b4f62f2e8), the same walks with `ALL=1`: each owner device also turns "Logins", "Files" and "Everything" on and off, and shares single files. Twelve walks, six with two owner devices and six with three, 27 minutes, 211 cuts, 12 removals: 0 faults.

- While all logins are shared, e finds also those of before; once they are not, none of them. 25 times logins were turned on or off for all, 45 times files (a turn of "Everything" counts as both).
- e found a file only if it was shared at some time, and every file that it had was what was saved, byte for byte: 136 files saved, 50 times one was given by itself and 14 times taken back.
- At the end e had all that is shared and no more, and no other file lay on its disk.
- e changed 94 logins, its own among them. Each change waited for the owner, once.

## The agent in e's place

Our vulti-agent (311bf151f) with the same program, steered over MCP: `agent.py`. Every login is ask-first for it. Twelve walks, 29 minutes, 213 cuts, 12 removals: 0 faults in 487 looks at all it is told.

- It was told of a login only while that was shared, and had its password only after an owner device had pressed Allow: 57 times allowed, 15 declined.
- An allowed login that the owner changed came by itself with the new password. A share that ended took the permission with it, once the agent had heard of the end. Ended and given again before it heard, the permission goes on.
- Its 151 saves are in the vault once each, its 39 changes wait for the owner. Removed, it says so and tells no login any more.

Before these runs the agent's script had faults of its own, and the model twice did not allow for what is right: an owner device that is behind gives what it has; and the permission above.

## Whether the walks find a fault

- A copy in which an owner device goes on sharing with a removed e: found in 3 of 3 walks where e was connected. Where e was off or cut off at the removal, that copy was quiet: it takes a removal with e connected to see it.
- Main before the members' mend, where a save of e's waited as long as e had a session: found, in the first of 3 walks; the other two were quiet.
- A copy in which what e saved is not shared with it: found in 3 of 3 walks.
- A copy in which a locked owner device says that it took a save of e's and drops one in three: not found in 3 walks. e keeps what it saved until the vault has shown it, and brings it again.

- A copy that never holds a login back from an agent: found at once. A copy that gives files although they are not shared: found, in 2 of 2 walks.

## Not covered

e with a vault of its own, two other persons, notes, cards and the other kinds, a member with a choice of its own, an agent that is given codes, the owner's answer to a change that waits, phones, real relays, a released app on either side. In the first table e changes only logins that the owner made; since then also its own.
