# A second device for the signed app's "Add device"

2026-12-26, for the Mac's queue. READ, not run: there is no Mac here.

**Since main `5c8e7405` the Blood app speaks to the network: for the Blood app beside the Swift one see `road/mac.md`.** This page is for two Swift apps.

## Answer

- **`partner.sh` is in the repository**: `reports/handoff/mac/first-build-probe-3/partner/`, since `0266af83`. It is the partner to use.
- **Neither `between.sh` nor `trio.sh` can be it.** `trio.sh` is three Blood apps that pass frames through a folder. `between.sh` needs Linux, Go and a relay of its own.
  Group C's link on main is the interface; the transport under it is still the folder, so the Blood app cannot reach a Swift app yet.
- **As written `partner.sh` would stop at once**, for two reasons, and a third would hold it:
  1. its folder is `$M/signed/partner/vault`, and the probe build refuses any path without `/mac3/a3/vaults/` in it (`Probe.swift:11`, "probe: no test folder");
  2. `join.txt` says `$M/...`, and the probe does not fill in variables (`Probe.swift:125`): it would wait for a file of that very name;
  3. `runs`, `shots` and `x` have to be there.

## The step

> **Second device for the signed app, by Bonjour on this Mac.** Needs attempt 3's probe build (`$M/a3/pr/bin/B`; if it is gone, `first-build-probe-3/build.sh`), the signed app
> with its test vault **open**, and the owner once: "Add device" asks for Touch ID. Test vault only. Both have the Bonjour type `_vultiblood._tcp`. The partner runs under
> `isolate.sb`, which lets nothing leave the Mac, and with no relay map, so this is the local way alone.
>
> ```sh
> export M=<the scratch folder that has a3/ and signed/>       # its path must end in /mac3
> R=<vulti-blood>/reports/handoff/mac; P=$M/signed/partner; V=$M/a3/vaults/partner; B=$M/a3/pr/bin
> rm -rf $P/x $V; mkdir -p $P/runs $P/shots $P/x $V
> swiftc -O $R/first-build-probe-3/partner/qr.swift -o $P/qr
> sed "s|\$M|$M|g" $R/first-build-probe-3/partner/join.txt > $P/join.txt; grep -c mac3 $P/join.txt        # 2
> VULTI_PROBE_DIR=$V VULTI_PROBE_NAME="Test Partner" VULTI_PROBE_SCRIPT=$P/join.txt VULTI_PROBE_LIMIT=900 VULTI_PROBE_SHOTS=$P/shots VULTI_BENCH_LIMIT=903 \
>   $B/launch /usr/bin/sandbox-exec -D HOME=$HOME -f $R/baseline-time/isolate.sb "$B/B/Vulti Blood.app/Contents/MacOS/Vulti Blood" \
>   -ApplePersistenceIgnoreState YES -AppleLanguages '(en)' > $P/runs/join.log 2>&1 &
> ```
>
> 1. In the signed app: Add device, Touch ID (the owner). The code is on screen.
> 2. A picture of that window to `$P/x/shot.png`, then `$P/qr $P/x/shot.png $P/x/pair.png`: "code read, N characters". **The code is a secret while it is on screen**: into no
>    report, and both pictures deleted afterwards. The partner waits 240 s for `pair.png`; start it again if the touch takes longer.
> 3. `$P/runs/join.log`: wants `ok   wait` after `drop`, with the screen `emergencyformtrue`, `unlocked` or `finished`; `failed` says why.
> 4. The signed app goes on to "Save your emergency key", since the new device replaces the old one: a person saves it. Then change a line in a login there, and look for it in the
>    partner within a second. It stays up 600 s.
>
> Report: which screens each showed, the times in the log, and whether the change came. At the end stop the partner by its process id and delete `$P/x` and `$V`.

## If the partner's dial is refused

Not seen, only possible (the Mac's note, `../handoff/mac/partner-mac.md`): `isolate.sb` lets nothing out but to `localhost`, and Bonjour gives the Mac's address on the network. The two Swift apps of attempt 3 found
each other under it, with both sandboxed. If `join.log` ends in `failed` here: a copy of `isolate.sb` in scratch with one more line at its end, `(allow network-outbound (remote ip "<this Mac's address>:*"))`,
by the address `ipconfig getifaddr en0` gives. If sandbox-exec refuses that line (it may take `*` and `localhost` alone; not known here), stop and say so; do not run the partner without the sandbox.
