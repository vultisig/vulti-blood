# The rig: link tests over the real internet

Rented machines (decision 94), two sets alike: `a` and `b` stand in two countries with `c` in a third for relays of our own, and so `d` and `e` with `f`. `c` is
also the desk for all of them.
The coordinator alone makes and deletes them. Test keys and test vaults only; nothing secret and nothing of a person's goes onto them.

- `start.py` prints a machine's first-start file: closed but for ssh from the desk, the desk's 80 and 443, 3300 to 3500, 8443, and UDP from 1024.
- `server.py` is the desk. It runs only what is signed with a key it knows (`/srv/rig/signers/NAME.pem`), once, within two minutes.
- `rig.py put FILE NAME` lays a file at `/srv/NAME` on all of them; `rig.py run a 'command' SECONDS` runs it there as root. Its head says how to make a key.

Several sessions use it: a measurement says `flock /srv/rig.lock` first on `c` for the first set, `flock /srv/rig2.lock` for the second, for a second load beside it spoils both.
