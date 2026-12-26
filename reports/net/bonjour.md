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

`../handoff/mac/bonjour-mac.md`, twice: 7 of 8. Each finds the other, reads address and port, hears the goodbye. **But Blood took a name Apple's responder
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

## Which Bonjour on Apple's systems: Blood's or the system's

**My view: the system's on macOS and iOS, Blood's on Linux and as the reference.** Not built. The fault above is mended, but it is one of a kind: a second responder on a
machine that has one.

| | Blood's own | The system's (`dns_sd.h`) |
|---|---|---|
| A taken name | mended, to be seen on the Mac | Apple's; what the Swift app has today, since `NWListener` registers there |
| Answers sent to one program | go to one of two at random | no second program |
| IPv6, several networks, a changed address, sleep | not there: about a third of the work left | there |
| iOS | joining the multicast group needs an entitlement that Apple grants on request (from memory) | the two Info.plist entries only (from memory) |
| Permission | macOS asked nothing in the runs; a signed app may differ | the same prompt as today |
| Tests | on Linux, all | the layer behind a stand-in on Linux; the calls only on a Mac |

**Cost**, estimated: some 250 lines in `ui_shell` and 100 of tests, one Mac round. `dns_sd.h` is plain C in the system library: register, browse, resolve, get the address,
and a socket to wait on, so **no Swift and no NWBrowser shim** (decision 38 allowed for one). It gives the same events as `bonjour.browser` (`Found`, `Lost`), so the link does not
know which it has. What is written stays in use: Linux, the tests, and the other side of every Mac test. **If the owner wants no Apple call here**, Blood's own does for a first Mac app
on one network with IPv4.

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

## Seen in JmDNS

- It reports an automatic-sync host as resolved once before its TXT record is in, so for a moment as a code host. `Mdns.kt` is not harmed: its sync browser
  waits for `auto=1`. Its code finder uses `list()`, which was right in every run.
- On loopback one JmDNS does not tell of another JmDNS's goodbye, with no Blood running either. The Blood heard the same goodbyes. Cause not looked for.

## Downloads

jmdns-3.6.5.jar, Maven Central, sha256 `d20cff6ee19a30c0f3ad7c0a0fe74652f0d0d7293e987d726989cdef66ae08af`. Its SHA-1 is the one
Maven Central publishes beside it (`cebb8f2f64f299cb6df2d393e2410deabdfbfe3c`); the app's repository has no Gradle verification data. JmDNS wants slf4j; a stand-in of 40 lines
(`checks/net/bonjour/jmdns/org/slf4j`) took its place, so no other jar was fetched.
