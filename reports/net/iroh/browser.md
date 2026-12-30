# Can the wasm app sync by a relay?

2026-12-30. A probe and a reading; nothing of it is in the wasm app.

## RAN

**Relays let a web page in** (`checks/net/iroh/browser/probe.js`: headless Chromium, a page of `http://127.0.0.1`, one WebSocket and one login to each, keys
made for it and thrown away). 6 of 6 public relays, once: iroh's use1-1, usw1-1, euc1-1, aps1-1 (as `iroh-relay-v3`; 0.4 to 0.9 s to the login's end) and
tailcat's tc301a and tc303a (`/derp`, subprotocol `derp`; 0.2 and 0.5 s). Before them the real iroh-relay 1.7.0 and Go's DERP server on this machine, 2 of 2. No packet
between two devices was sent. tc302a: not tried. Firefox and Safari: not run.

**Our QUIC and relay client run as wasm** (scratch package, `wasm32-unknown-unknown`, one thread, no import left): 20 of 20 handshakes of `bquic` with itself, with raw
keys and X25519MLKEM768, about 3 ms for both sides, in Node 22; the relay client writes its request. 0.93 MB more at `--opt z`, 0.40 MB of it after gzip, less what the app has already.

## READ

- iroh-relay 1.7.0: a browser can't send its login in a header, for it can't export from TLS; the relay then sends a challenge and takes the signature. Our client answers
  that today, so no format changes. A page gives and takes whole messages, so of our client only the HTTP request and the WebSocket's own framing fall away.
- tailscale's DERP server takes a WebSocket from any origin (`OriginPatterns: "*"`), for browsers on purpose.
- The road has threads and the wasm app has one, so the road does not go in. The app's `Link` service is where the wasm app has its in-memory network now; the
  relay's goes there.
- The released Kotlin engine (Android, Windows, Linux) takes only addresses that begin with `tc` (`Tailcat.parse`); the Swift one also a bare `vn`. A browser with iroh
  alone has a bare `vn`. So it can scan a released device's code, but one that it shows to a Kotlin device, and later dials to it, need tailcat too.
- The page's Content-Security-Policy has `connect-src 'self'`: the relays' hosts have to be named there.
