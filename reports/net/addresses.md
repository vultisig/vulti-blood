# tailcat addresses in Blood (`blood/net/tcaddr`)

2026-12-26, Linux x86-64, upstream's Blood 0.0.23. An experiment; nothing here ships. Stage 2 of `plan.md`.

## Answer

It reads and writes `tc...` addresses as tailcat v0.8.0 does, byte for byte. **0 mismatches** against tailcat's own code.
A released app's address with its iroh one inside is read as if that were not there. (Taking the two apart and joining them went with iroh, 2026-12-27, `without-iroh.md`; it was never called.)

| Run, on each back end | Result |
|---|---|
| Addresses tailcat made, 2 seeds of 20,000 | 36,731 read the same and written the same; 3,269 refused, all of the kinds below |
| The same damaged, 240,000 | 49,336 read the same, 153,752 refused by both, 36,912 refused by the Blood alone; none taken by the Blood alone |
| With an iroh address in it, 2 seeds of 20,000 (27 Dec) | 34,974 read the same as without it, and by tailcat too |
| Broken copies | 9 of 9 caught (`checks/net/tcaddr/broken.txt`) |

Speed, best of 15, the machine **not** quiet (load 18): reading 651 ns against tailcat's 3,850 (0.17), reading and writing 1,035 against 8,233 (0.13). clang the same within 5%.

Commands: `checks/net/tcaddr/run.sh SCRATCH TAILCAT 20000`, about 85 s.

**Stricter than tailcat on purpose**, since an address may come from a scanned code. Refused: over 600 characters (the apps' limit); no server key or no disco key, which tailcat dials
until time runs out; the hybrid handshake, which no Vulti app offers; a key that is one of tailcat's but for its case; a key twice; null; open lengths; a tag on a value it reads.

The first run found two faults here: a hybrid address was called malformed, and null or tagged keys were passed over that tailcat refuses.

## Upstream

`pkg/cbor` does the CBOR, fetched by the package manager at 0.0.23's own commit (`package.lock`), and `std.enc` the base64url. Nothing of either was written here.

## Secrets

An address holds the pre-shared key. Bytes and keys are wiped on every path; **the text itself is the caller's**, and `encode` gives it back as text. Residue was not scanned.

## For the owner

**By reading only, no Swift was run: a scanned code can stop the Apple app.** `Iroh.split` (`apple/Shared/Core/Iroh.swift:92`) loops over `3...min(400, bytes.count)`. With one or two bytes
that range ends before it starts, which Swift treats as a fatal error. The address `tcoQ` is one byte that passes the check before it. `Tailcat.dial` calls `split` on any address of 1 to 600 characters
that starts `tc`; `split_qr` in the core checks only its length and that it is text. Kotlin's `3..1` is empty and does no harm. One guard mends it.

## A trap for harnesses

`go build` does not see that a static library changed, and links the old one. The first fix here seemed to do nothing for that reason. `run.sh` gives each library a folder named after its hash.
