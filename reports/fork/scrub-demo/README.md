# Scripts behind `../scrub.md`

As run, with this machine's scratch paths left in (`env.sh` set the fork compiler, its cache and its
standard library store). Test keys only; nothing prints a secret.

- `demo.sh` builds a copy of a port and puts `@scrub` above named functions; `d2.sh` to `d8.sh` say which.
- `res.c`, `case.py`: the stack search for seal and passkey. `v3.c`: the same for vault3.
- `cs.c`, `cs.py`, `kept384.py`, `d9.sh`, `d10.sh`: cosign `prove_holds`.
- `smart.py`: moves single secret multiplications to a scrubbed copy of `mmul`.
- `residue.txt`, `time.txt`: raw results (`residue.txt` holds the runs of `d2.sh` only).
- `pk.c`, `stub.S`, `pk.sh`: all registers at the very return of passkey's calls (needs AVX-512), and the
  stack. `heap.blood`, `h.c`: a freed buffer. `d13.sh`: the three ports on `vulti/all`.
