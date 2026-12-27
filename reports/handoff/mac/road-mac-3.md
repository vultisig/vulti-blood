# Three devices again, the harness's own Bonjour type, nearby copies: entry 82

- **(a) Trio, 5 runs (wanted 169 / 0): 169/0 five times. No hang.** This afternoon 3 of 5 runs hung.
- **(b) The patched Swift harness compiles, holds `_vulti._tcp` 0 times, and announced `_vbharness._tcp`.** Its `--auto` part: 474 ok, 0 FAIL. The 5 s browse of `_vulti._tcp` was NOT run (below).
- **(c) `nearby-copies.patch` applies; with it 26 of 26 copies caught, exit 0.**

2026-12-27, 17:57 to 18:10 +04, macOS 26.6. vulti-blood main `d01d1af4` (holds b53a0f06), toolkit `4b4cde86` (PIN), fork compiler 0.0.23, everything in fresh scratch folders (`SCRATCH/mac3/e82`), `nice -n 19`,
4 jobs. Made-up vaults, software keys, all devices on this one Mac. No public connection.

## (a) The trio

Workspace and `vulti-ui` build: exit 0. `trio.sh` as in main, `VULTI_NET=l VULTI_KIND=_vbtrio._tcp VULTI_PORT=47863 VULTI_STAMPS=1`, 17:59:38 to 18:01:43.

Time from C's own lock to its `drop` of B's code, ms (`road-mac-3/trio/gaps.txt`; the same script gives this afternoon's figures from its logs):

| Run | Lines | renamed vault | made on three | made on two, one added |
|---|---|---|---|---|
| 1 | 169 / 0 | 63 | 65 | 175 |
| 2 | 169 / 0 | 287 | 433 | 161 |
| 3 | 169 / 0 | 169 | 61 | 60 |
| 4 | 169 / 0 | 138 | 67 | 66 |
| 5 | 169 / 0 | 62 | 645 | 160 |

- 6 of the 15 vaults were at or under 66 ms and none hung; this afternoon 3 of 7 did.
- **What this does not show:** that the two mends are the cause. The build before them was not run again beside this one, and no gap today was as short as two of the three that hung (54 and 58 ms; the shortest today is 60).
- As no run hung, the 5 runs with a 1 s wait and the `dns-sd` browse beside a run were not done.

## (b) The Swift harness

`harness-type.patch` applied cleanly to a scratch copy of the source at 3f6bfc16 (`git archive`; the built libraries copied from the `baseline` worktree, nothing changed there). `VultiHarness`, Debug, arm64: BUILD SUCCEEDED.
The bundle id was set to `org.vulti.blood.harness` on the command line, signed ad hoc, no team.

| | Patched | Same source, patch taken out |
|---|---|---|
| `strings VultiHarness \| grep -c '_vulti\._tcp'` | **0** | 1 (compiled only, never run) |
| `_vbharness._tcp` in it | yes | not looked for |

The second column shows that the check can fail. **It was shown for Debug alone.** Both names are at most 15 bytes, and an optimised Swift build may keep such a short text inside the code, where `strings` does not see it. So 0 in a
Release build would not be enough; none was built.

One `--auto` run, 18:06:00 to 18:06:46, after the count: "all checks passed". Read first: temporary folder, keys and secrets in memory, no tailcat node, no use of the clipboard on this path.

- `dns-sd -B _vbharness._tcp`, 5 s from the harness's Bonjour step on: one instance under a random name of 16 hex characters came at 18:06:24.959 and went at 18:06:26.473 (on two interfaces).
- **Nothing under `_vulti._tcp`: shown by the 0 in the program, not by a browse.** Entry 82's task asked for a 5 s browse of that type; my orders also said never to use it. I kept to the stricter one. The released app is
  running here and may announce that type itself, so a count alone would not have said whose it was.
- Its sockets in those 5 s: this Mac's own addresses only, no port 47823 (sampled about once a second).

## (c) nearby-copies.patch

On a scratch copy of `broken-copies.sh` with 4 jobs in place of all cores (the only other change):

| | Caught | Exit |
|---|---|---|
| As in main | 19 of 21 | 1 |
| With the patch | 26 of 26 | 0 |

Without it TWO copies change nothing, not one: "the resolved question left open" and "one that answers pushed out". The patch mends both.

## Not run

- The browse of `_vulti._tcp`; a Release build of the harness; its other parts.
- The 1 s wait runs, and the build from before the mends as a control.
- `walk.sh`, `pair.sh`, the automatic sync, Blood beside Swift: not in this entry.

## Slips and leftovers

- `log show` was asked about the harness's own process: 0 lines, so it says nothing either way.
- The scratch copy of vulti-blood was made with a local `git clone --shared`, as in the runs before.
- Left: the scratch folder, with the test vaults and logs of all five runs. None of my programs is running.
