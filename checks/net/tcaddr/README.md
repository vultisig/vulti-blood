# Checks of blood/net/tcaddr

Report: `reports/net/addresses.md`. On PATH: `blood` 0.0.23 (`. reports/fork/upstream-0.0.23/use.sh 23rel`, then its folder `bin/23rel`), `go`.
`BLOOD_PKG_CACHE` must name the cache that has upstream's `cbor` (`blood pkg fetch` in `blood/net/tcaddr` fills it).

- `run.sh SCRATCH TAILCAT [ROUNDS]`: against tailcat's Go, both back ends; addresses with a released app's iroh part in them too. About a minute with 20000.
- `broken.py SCRATCH TAILCAT [NUMBER ...]`: 9 broken copies. Last run: `broken.txt`.
