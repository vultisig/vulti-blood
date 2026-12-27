# Queue entry 21b: the second device for the signed app, as far as no person is needed

2026-12-27 06:12 +04, the Mac session. Main `6d32d275`. Text followed: `reports/net/partner-mac.md`.

## Outcome

- **The step as written works up to the point where a person is needed.** The partner (attempt 3's probe build, id
  `org.vulti.blood.second`, under `isolate.sb`) started, showed its window, and went through `wait locked` (32 ms) and
  `axout` (551 ms); it was then waiting for `pair.png`. Stopped by its process ids after 25 s; `x` and the partner's
  vault folder deleted. Log: `partner-mac/join.log`.
- Attempt 3's probe build is still there (`a3/pr/bin`), so `build.sh` was not needed.
- `qr.swift` compiles as written (no output; 71,280 bytes).
- `grep -c mac3 join.txt` gives 2, as wanted.
- Not run: steps 1 to 4 (Add device with Touch ID, the code's picture, the emergency key, the changed line).

## Places where the page is wrong or may be

1. `rm -f $P/x/*` right after `mkdir -p`: in zsh an empty folder makes the line stop with "no matches found" (the
   lines after it still ran here because each is its own command). `rm -rf $P/x; mkdir -p $P/x` does not.
2. The log says `tailcat: server did not start (tailcat status 5: no relay region was given, and choosing one is not
   done here)`: expected by the page ("with no relay map"), noted so that it is not taken for a fault.
3. **Not tested, by reading only:** `isolate.sb` allows outbound connections to `localhost` alone. If the partner
   dials the signed app at the Mac's own LAN address as Bonjour gives it, the sandbox will refuse it. The first try
   with the owner will show; if `join.log` says `failed` with a refused connection, this is the place.
4. The page's step 2 needs a picture of the signed app's window: the Mac session's tools can take one only if the
   window is not a protected one; the code is a secret while on screen, so the owner may prefer to take it
   (`screencapture -w $P/x/shot.png`, click the window).

## Needs the owner

With the signed app's test vault open: start the partner with the page's command block (with point 1's change), then
Add device and Touch ID, the picture to `x/shot.png`, `qr`, and steps 3 and 4 of the page.
