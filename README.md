# Stored proof certificates of vulti-blood

One file, `verification-evidence.tar.xz`: the `.bproof` certificates that `verification/` on main names
in `verification/inputs.json`, each by its SHA-256. The archive's own SHA-256 is in
`verification/evidence.sha256` on main. `python3 -B verification/evidence.py fetch` on main puts them
in place and refuses anything else.

One commit for each archive. This branch shares no history with main and is never merged into it.
