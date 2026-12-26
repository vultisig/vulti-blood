# The second device for the signed app

`partner.sh NAME SCRIPT LIMIT` starts attempt 3's probe build (`$M/a3/pr/bin/B`,
sandboxed by `baseline-time/isolate.sb`, software keys in files, its own
folder, name "Test Partner") and runs a probe script in it. `$M` is the Mac
session's scratch folder. `join.txt` waits for a picture of the signed
app's pairing code, drops it on the window and waits for the join.
`qr.swift` reads the code in a screenshot and draws it again clean; it
prints only the code's length.

Written by the signed-app agent on 2026-12-26; not yet run through to a
joined device.
