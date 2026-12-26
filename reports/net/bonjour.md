# Bonjour in Blood (`blood/net/bonjour`)

2026-12-26, Linux x86-64, upstream's own Blood 0.0.23 binary (#304e45c1). An experiment; nothing here ships.

## Answer

- **It works with the real peer.** JmDNS 3.6.5, which Vulti's desktop app has, and the Blood find each other over multicast on 127.0.0.1, both
  kinds of host, names with dots and accents, and hear each other's goodbyes. 26 of 26 expectations, on each back end; 27 of 27 since a name taken by another program on the same machine is tried too.
- **Not tried:** Apple's and Android's own mDNS, a real network, IPv6 multicast, macOS.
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
| Blood's own tests, debug and release | 14 of 14 in each; with the mend below 15 of 15, debug |
| Against JmDNS, `live.sh` | 26 of 26 on each back end; with the mend 27 of 27, built-in back end |
| Broken copies, `broken.py` | 26 of 26: `checks/net/bonjour/broken.txt` |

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

## For the Mac's queue

> **Bonjour in Blood beside macOS's own responder** (early: it decides whether the app's Bonjour is Blood or a Swift shim, decision 38). Main at the
> commit that adds `checks/net/bonjour/mac.sh`, or later; `blood` 0.0.23 on PATH; a Mac on a local network, no other device needed.
>
> ```sh
> checks/net/bonjour/mac.sh /tmp/vb-bonjour        # about 25 s after the build; or with this Mac's address as a second argument
> ```
>
> Wants eight lines `ok` and "all as expected". It uses the service type `_vbprobe._tcp`, so no Vulti app sees it; the local network can see three
> names for some seconds, and nothing listens behind them. If macOS asks whether the terminal may use the local network, that is a person's to answer:
> put it under "Needs the owner". Please report:
> 1. The output, and on a FAILED line the files it names.
> 2. Run it twice: once as it is and once with the firewall in the state it was not in, **only if** that needs no password; else say which state it was.
> 3. `lsof -nP -iUDP:5353` while it runs: who shares the port.
> 4. If all of Blood's lines fail and Apple's own do not: whether `bonjour browse ADDRESS 5 _vbprobe._tcp` says anything on stderr, and stop there.
>
> Not part of it: a signed app in the sandbox (needs `NSLocalNetworkUsageDescription`, `NSBonjourServices` and, for a program that joins the
> multicast group itself, perhaps more than those; from memory). That comes with the app.

The script ran here with a stand-in for `dns-sd` that prints as I remember Apple's: 8 of 8, and a goodbye left out was told. A pattern may still need a
mend on the Mac.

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
