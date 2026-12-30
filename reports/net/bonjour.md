# Bonjour in Blood (`blood/net/bonjour`)

2026-12-26, Linux x86-64, upstream's own Blood 0.0.23 binary (#304e45c1). An experiment; nothing here ships.

## Answer

- **It works with the real peer.** JmDNS 3.6.5, which Vulti's desktop app has, and the Blood find each other over multicast on 127.0.0.1, both
  kinds of host, names with dots and accents, and hear each other's goodbyes. 26 of 26 expectations, on each back end; 27 of 27 since a name taken by another program on the same machine is tried too.
- **On a Mac** it finds Apple's responder and is found; a name Apple held was taken, mended since and not seen there yet (below).
- **Not tried:** Android's own mDNS, two machines, IPv6 multicast.
- There is no Rust to port here. The apps use Network.framework, `NsdManager` and JmDNS. The Blood is written from RFC 6762 and 6763, and tested against
  JmDNS (behaviour) and simple-dns 0.13.1 (bytes), the parser iroh brings and `vulti-net`'s lock file pins.

## What the apps say (read at `3f6bfc16`)

| | Host showing a code | Automatic-sync host |
|---|---|---|
| Service | `_vulti._tcp`, `local` | the same |
| Instance | the device's name (`user@computer`) | 16 random lowercase hex characters, new each start |
| TXT | empty | `auto=1`, nothing else |
| Port | 47823 if free, else any | any |

What each guest checks differs a little, with no effect while every host does as above:

| | Sync guest | Guest with a scanned code |
|---|---|---|
| Android | name is 16 hex and `auto=1` | name is not 16 hex and no `auto=1` |
| Desktop | the same | no `auto=1` only |
| Apple | `auto=1` only | name is not 16 hex only |

The Blood follows Android. **Nothing in Bonjour is authenticated**: anyone on the network can advertise, answer or say goodbye for another. The Vulti
session inside does all the pinning.

## The parts

| File | |
|---|---|
| `dns.blood` | messages: read and write, with name compression |
| `responder.blood` | probing, renaming, announcing, answering, goodbye |
| `browser.blood` | asking, the cache, what came and went |
| `vulti.blood` | the table above |
| `live.blood`, `tool.blood` | one socket on one IPv4 interface; a program for trying it |

The two machines have no socket and no clock in them, so the tests run ten minutes of network in a moment.

## Run

| What | Result |
|---|---|
| Messages against simple-dns, 2 seeds of 40,000 rounds, each on the built-in back end and on clang | read 160,000 and written 160,000 a back end, the bytes equal to the reference's; **0 mismatches** |
| The same damaged, and edges made by hand | 210,619 read the same, 731,996 refused by both, 17,385 looser on purpose (below), a back end; **0 mismatches, 0 traps** |
| Blood's own tests, debug and release | 14 of 14 in each; with the mends below 17 of 17 in each |
| Against JmDNS, `live.sh` | 26 of 26 on each back end; with the mends 27 of 27 on each |
| Broken copies, `broken.py` | 28 of 28: `checks/net/bonjour/broken.txt` |

The first run of the broken copies let 6 of 24 through: five for want of edge cases in the generator, one for want of a test. Both were added.

**Looser than simple-dns on purpose**, so that one odd record does not cost the whole message: the reserved header bit (RFC 6762 18.10 says to ignore it),
classes and question types simple-dns has no name for, and the inside of record types not used here, which are kept as bytes.

**Speed** (`vn-bonjour 1 1 bench`; other jobs were running, best of 15): reading 1,245 ns a message against 1,645 (0.76), reading and writing 0.99. clang the
same within 3%. JmDNS was not timed.

## Two programs on one machine: a fault found and mended

Every Mac has Apple's responder on port 5353 already, so this is the usual case there. Found while the Mac's probe was written: a second Blood
responder took a name the first one had, 3 times of 3, and the first saw nothing wrong until it was told. The probe asked for an answer to itself
alone (QU), and such a packet reaches only one of the programs that share the port (RFC 6762 section 15.1).

- A probe now asks for its answers in the open.
- A question from an address of this same device is answered in the open, whatever it asks for.

After it the second one calls itself "(2)", 3 of 3, and beside JmDNS too. What is left: when a **third** device answers this one alone, the packet may
reach Apple's responder instead, or ours in its place. Neither can be helped by a program that shares the port; asking again covers it.

## Beside macOS's own responder: what the Mac found

`../archive/mac/bonjour-mac.md`, twice: 7 of 8. Each finds the other, reads address and port, hears the goodbye. **But Blood took a name Apple's responder
held.** What the logs and Apple's own source say (read only, nothing taken over; `apple-oss-distributions/mDNSResponder`, tag mDNSResponder-2881.0.25; the Mac's
macOS 26.6 may have another version, and the part for macOS alone is not published there):

| | |
|---|---|
| Blood asked for 0.5 s | three probes, 250 ms apart, as RFC 6762 section 8.1 has it |
| Apple repeats a record to everyone at most once a second | `mDNSCore/mDNS.c:8524-8529`, for probes too; the RFC (section 6) allows 250 ms for those. An answer to the asker alone (QU) has no such limit (`:8531`), but on the same Mac it goes astray, see above |
| It announces a new name some 0, 1, 3 and 7 s after it has it | `:935`, `:954`: four times, the wait doubling |
| So 3 s after "registered" it is silent for a second | the script's probe came 3.3 to 3.5 s after, in both runs, too late to hear the announcement itself |

This fits both runs to within some 0.3 s. **It is not proven**: nobody saw the packets.

- **Mended**: a fourth probe, 1.1 s after the first. Whatever a holder said before this one listened is then more than a second old. A device shows up 0.6 s later
  than before (1.35 to 1.6 s after its start).
- **Test on Linux**: a holder that keeps Apple's rule, asked 0 to 1.1 s after it last spoke, 69 cases. Without the mend it fails, with it all pass. An answer written by
  hand in Apple's shape (compressed names, NSEC, an OPT with an owner) is read and taken for a clash, so the reading was not the fault.
- My first guess, that Apple passes over clashes on its own machine, is **wrong**: its source has no such rule, and 3.4 and 3.5 s after Blood took the name it withdrew
  its own "Apple two" (`apple-browse`: "Rmv" 1.6 and 1.5 s before the script stopped `dns-sd`).
- Not explained: `dns-sd -R` did not say "registration removed" then, as `mDNSShared/uds_daemon.c:1083` would have it. The new script leaves it running longer.

## For the Mac's queue

> **Bonjour beside macOS's responder, again** (after entry 20). Main at the commit that adds the fourth probe, or later; everything else as in entry 20. A **new**
> scratch folder, or the old program runs again:
>
> ```sh
> checks/net/bonjour/mac.sh /tmp/vb-bonjour-2      # about 30 s after the build
> ```
>
> Wants ten lines `ok` and "all as expected". The probe comes at the same moment as in the failed runs. New: Apple is asked for a name that Blood has ("Apple calls itself
> another"), and must keep its own. Twice, please, and all files if a line fails; `apple-two` and `apple-rival` in any case. No setting of the Mac is changed.

The script ran here with a stand-in for `dns-sd` (Blood's own responder behind it): 10 of 10. That says the script works, nothing of Apple's.

## On Apple's systems: the system's own Bonjour (decided)

By the coordinator on 2026-12-26, after the proposal here: `dns_sd.h` on macOS and iOS, built in `ui_shell` by the shell session; Blood's own on Linux and as the
other side of tests. Reasons: it is what the Swift app does, and it brings IPv6, several networks, changed addresses, sleep and one responder on the machine. On iOS
joining the multicast group oneself needs an entitlement Apple grants on request (from memory).

### The interface: `nearby.Nearby` (`blood/net/nearby/nearby.blood`)

A package of its own with nothing behind it, so `ui_shell` can take it without the rest. Two layers: `here.Here` (done, Linux), and the shell's. Four calls:
`announce(name, kind, port, txt)`, `look(kind)`, `next(handle)`, `end(handle)`. The rules are in the file; the ones that shape a layer:

- **Nothing waits.** `next` is called at least every 100 ms while a handle is open, always by the one thread that uses it, and that is not the main thread. So
  `DNSServiceProcessResult` can go in there, after a look (`poll` with no wait) whether `DNSServiceRefSockFD` has something, and no thread, run loop or dispatch queue is needed.
  Callbacks then come on that thread, inside `next`.
- **The layer has no state** and the service is `shareable`, because it is called from a thread the app starts; a layer with state is refused there (`worker_violation`).
  What belongs to a handle lies behind its number: `std.hot`'s boxes, as in `here/here.blood`, `open_of`.
- `Found` carries **addresses, not a name to resolve later**: browse, resolve and get the addresses belong to the layer. It may come at the first address and again with more.

| `nearby` | `dns_sd.h` (from its header) |
|---|---|
| `announce` | `DNSServiceRegister`, flags 0 (so it renames), interface 0 (all), domain and host none, port in network order, the TXT as given; its callback with the "add" flag is `Up` |
| `look` | `DNSServiceBrowse`, interface 0, domain `local.` |
| found | per interface and name: `DNSServiceResolve` (port, TXT, host), ended after its first answer; then `DNSServiceGetAddrInfo` for both families on **that interface**. The scope of an IPv6 link-local address is in the `sockaddr` it gives: `SocketAddr.v6_scoped` |
| `Lost` | when the last interface that had the name has taken it back |
| `Failed` | an error of any of them, e.g. "not permitted" (no to the local network prompt) or the service having restarted. Not for a resolve alone: that instance is only not found |
| `end` | `DNSServiceRefDeallocate` for each; the system says the goodbye |

### What the Swift app registers and looks for (at `3f6bfc16`, `apple/Shared/Core/`)

| | Host showing a code | Automatic-sync host |
|---|---|---|
| Registers | `HostServer.swift:71-83`: the device's name, `Wire.serviceType` (`Wire.swift:10`, `_vulti._tcp`; the experiment's branch has `_vultiblood._tcp`), no TXT | `AutoSync.swift:30-45`: 16 random hex characters, TXT `auto=1` |
| Port | `HostServer.swift:107-128`: 47823 without reuse, any if that is taken within 3 s | any |
| Looks | `HostLocator.swift:33, 47-60`: every instance but names of 16 hex | `AutoSync.swift:2522-2550`: those with `auto=1`, each once for each appearance |
| Failure | a code: ends | `AutoSync.swift:1455`, `2530`: begun anew by whoever started it |
| Domain, interfaces | none given, so the system's; peer-to-peer (AWDL) is not asked for | the same |

`NWListener` listens on IPv4 and IPv6 at once and `NWConnection` tries a host's addresses itself; with this interface both are the link's work (`blood/net/road`).

| Of the system | Who does it |
|---|---|
| Several networks, addresses that change | the layer's `DNSService` calls with interface 0: nothing to do |
| Sleep | nothing to do: the system takes the names back and announces them again. The link's own connections are looked at after waking by the link |
| The permission | asked by the system at the first call; `NSLocalNetworkUsageDescription` and `NSBonjourServices` with the type in the app's Info.plist (from memory) |

**A probe for it on the Mac** is `checks/net/bonjour/mac.sh`'s other half: Blood's own `here NAME PORT SECONDS _vbprobe._tcp` (`here.tool.main`) beside a small program that does the same over the
shell's layer. Wanted: each finds the other with an address it can connect to; the same name twice gives "(2)"; an IPv6 address with its scope; `Lost` within 2 s of the end.

**Ran here** with `here.Here`: two programs with one name, the second becomes "(2)", found and lost both ways; a device with two networks, one of which gets another
address after 5 s: announced and found again on the new one.

## Left out

- IPv6 multicast (`ff02::fb`): std has no join for it. Addresses in AAAA records are read and written.
- More than one interface; noticing a changed address (Mdns.kt looks every 10 s): the caller stops and starts again.
- Checking that a packet's sender is on the local network (RFC 6762 section 11).
- One duplicate is not held back: an answer another device has just given (section 7.4).

## Gaps in upstream, for the fork's list

| Missing in 0.0.23 | What was done |
|---|---|
| Any DNS message codec or mDNS | written here |
| `SO_REUSEADDR`/`SO_REUSEPORT` before `bind` on a UDP socket (`std.sys.Net.bind`) | `std.os.set_option`, which needs `std.os.Libc` and so an `ffi` entry |
| Names for `IP_MULTICAST_IF`, `IP_MULTICAST_TTL` | constants of our own; macOS's are read, not run |
| IPv6 multicast join; IPv6 in `local_addrs` | not done |

## With the released app (2026-12-30)

Our Linux app, no window, and the released engine of tag v26.9 with the released desktop app's own `Mdns.kt` over JmDNS 3.6.5, on two network
namespaces with a cable between them (`checks/net/iroh/app/released/near.sh` and `pair.py`, on `vulti-wip/iroh-on`). One device added to the other's vault, then two
unlocks, each showing the code once, with a login made and changed on each side; all over the local network.

| | runs | checks |
|---|---|---|
| 47823 free on both | 6, half with the vault made by each | 84 of 84 |
| 47823 taken on both | 6, the same | 96 of 96; nobody went to 47823 |
| taken, our next code scanned 1 s and 10 s after it is up | 6 | 102 of 102 |
| taken, scanned at once (some 0.1 s) after our last one closed | 3 | fails: refused at the last code's port |

**The released engine follows the port that is announced, with one catch, which cost every second code of ours before.** JmDNS keeps a name for up to 10 s after
its goodbye (its reaper's round). A name that comes back in that time with another port is written into its cache, but its `list()`, which the released finder asks, goes on
giving the old port: for all the 30 s that were tried, where a person's next scan is refused. A released desktop host does not run into it, by luck: it holds its own old name for taken and
becomes "Name (2)". So on another port than 47823 ours is announced as "Name (port)" (`road.blood`, `known_as`). With 47823 free nothing changes. The last row of the table
is left, and a released host has it too (0.3 s after its next code: the old port; after 1 s the new one).

A released person may see the port behind our device's name for the moment of connecting. Not run: Apple's and Android's finders (READ: they ask the system for the port at
each connection), our app as built for them and for Windows, automatic sync between the two by this way.

## Seen in JmDNS

- It reports an automatic-sync host as resolved once before its TXT record is in, so for a moment as a code host. `Mdns.kt` is not harmed: its sync browser
  waits for `auto=1`. Its code finder uses `list()`, which was right in every run then; not when a name comes back with another port (above).
- On loopback one JmDNS does not tell of another JmDNS's goodbye, with no Blood running either. The Blood heard the same goodbyes. Cause not looked for.

## Downloads

jmdns-3.6.5.jar, Maven Central, sha256 `d20cff6ee19a30c0f3ad7c0a0fe74652f0d0d7293e987d726989cdef66ae08af`. Its SHA-1 is the one
Maven Central publishes beside it (`cebb8f2f64f299cb6df2d393e2410deabdfbfe3c`); the app's repository has no Gradle verification data. JmDNS wants slf4j; a stand-in of 40 lines
(`checks/net/bonjour/jmdns/org/slf4j`) took its place, so no other jar was fetched.
