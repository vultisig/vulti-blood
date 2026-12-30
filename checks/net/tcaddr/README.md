# Checks of blood/net/tcaddr

Report: `reports/net/addresses.md`. On PATH: `blood` 0.0.23 (`. reports/fork/upstream-0.0.23/use.sh 23rel`, then its folder `bin/23rel`), `go`, `kotlinc`, `java`.
`BLOOD_PKG_CACHE` must name the cache that has upstream's `cbor` (`blood pkg fetch` in `blood/net/tcaddr` fills it).

- `run.sh SCRATCH TAILCAT VULTI [ROUNDS]`: against tailcat's Go and the app's Kotlin, both back ends. About 70 s with 20000.
- `broken.py SCRATCH TAILCAT VULTI JAR [NUMBER ...]`: 12 broken copies. About 7 minutes. Last run: `broken.txt`.
