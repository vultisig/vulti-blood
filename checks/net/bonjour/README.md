# Checks of blood/net/bonjour

`blood` 0.0.23 on PATH first: `. reports/fork/upstream-0.0.23/use.sh 23rel`. Report: `reports/net/bonjour.md`.

- `run.sh SCRATCH [ROUNDS]`: messages against simple-dns 0.13.1, both back ends. About 30 s.
- `live.sh BONJOUR JMDNS.jar SCRATCH`: against JmDNS over 127.0.0.1. About 14 s. BONJOUR is
  `cd blood/net/bonjour && blood build bonjour.tool.main --release -o BONJOUR`.
- `broken.py SCRATCH`: 28 broken copies, each of which must be caught. About 4 minutes. Last run: `broken.txt`.
- `cd blood/net/bonjour && blood test .`: the state machines against each other.
- `mac.sh SCRATCH [ADDRESS]`: on a Mac, beside macOS's own responder, on the local network. About 30 s. An older one ran on a Mac: 7 of 8 (`reports/net/bonjour.md`).
