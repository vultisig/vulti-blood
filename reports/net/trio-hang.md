# The trio's hang on the Mac

2026-12-27, Linux x86-64, Blood 0.0.23. The Mac's logs: `reports/handoff/mac/road-mac-2/trio/` (main `e1ff7a76`), 3 runs of 5 hang.

**Two faults found by reading, each reproduced here by a test, each fits the hang; both mended. The Mac has since run the trio 5 times without a hang (`../handoff/mac/relay-again-3.md` and the queue; before, 3 of 5 hung). The 66 ms are not explained.**

## What the logs say

In each hang the host B stays at "hosting" and the guest C at "working" until C's 30 s of looking (`SEARCH`, road.blood) are over. So C's session was there and looked, and B never got a `hello`.
C asked somebody else, or nobody. Three vaults run at once: up to three programs called "Phone B" are on the network, and the name goes from one to the next.

## 1. macOS says nothing when a name comes back with another port (`nearby_apple`)

We asked the system for an instance's port once, when browsing first named it, and never again. From Apple's source (`mDNSResponder` at `d4658af3`, `mDNSCore/mDNS.c`, READ, not run):

- after a goodbye the records stay for one more second; the name announced again in that second is only renewed (9640 to 9655), so browsing says neither "gone" nor "come";
- the record with the old port is given one second to live when the new one comes (from 10524), so a question asked in that second can be answered with the old port first.

`uds_daemon.c` 3595 on: an open `DNSServiceResolve` answers again with each new record. We had closed it after its first answer. C then dials a dead port every 0.5 s for 30 s. The Swift app is not hit: it hands the
system the name for each connection. Linux is not hit either: our own Bonjour there follows the port.

Now the question stays open as long as the instance is there; another port or host replaces the old one. It costs a second socket per instance, so at most 48 instances are held (was 64).

## 2. A host that ends without a word blocked its name (`road`)

A guest does not send its `hello` twice to one host, which it knows by name. A host that said "unknown session" was already excepted; one whose program ended after the system had taken the `hello` was not, and the next
device of that name was never asked. Session C found the same by reading. Such a host does not speak for its name any more. If it had taken the code, the next one asked says "unknown session", so nothing is lost.
The Swift app has this fault too (`HostLocator.swift`, `tried` by endpoint, which is the name): for the owner.

## The 66 ms

Hung: 54, 58, 66 ms from C's lock to its drop; 4 of the 12 that passed were as short. Here 10 of 18 were at or under 66 ms and none hung (Linux, a scratch copy of the app that polls faster). So a short gap alone does not do
it. Both faults depend on which "Phone B" left when, which the logs of the hung vault alone do not show.

## Ran

| | |
|---|---|
| `nearby_apple`'s tests | 12 of 12; the 3 new ones failed before |
| Broken copies of it, with `nearby-copies.patch` | 26 of 26 caught |
| `mac/ui-shell/nearby/build.sh` on Linux, and compiled for macos-arm64 | well |
| `road.py` | 124 of 124; the new line (`heirs`) failed before, 20 s |
| Broken copies of the road, 43 and 44 | caught |
| `blood test blood/net` | 223 of 223 |

**The Mac:** 5 of 5 whole at `d01d1af4`.

## For the Mac

1. Build from this commit or later; `trio.sh` 5 times, stamped, as before. Keep the logs of all nine programs, not only of the vault that hangs.
2. If one hangs: `dns-sd -B <type>` with its times beside the next run says which "Phone B" came and went.

`nearby-copies.patch` is for `mac/ui-shell/nearby/broken-copies.sh`, which is not mine: one copy there breaks a line that is gone now, so without the patch that script fails.
