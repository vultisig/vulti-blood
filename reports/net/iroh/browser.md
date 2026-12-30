# Can the wasm app sync by a relay?

2026-12-30. **It can, by iroh's relays.** Off until it is turned on; the switch for a visitor is not there yet (the wasm session's). Unaudited. First the probe and the
reading that came before, then what was built.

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

## Built

- `blood/net/iroh/page`: `node.blood`, this device on iroh for a program with one thread and no socket; `lane.blood`, sessions over it with the road's rules and times
  (codes, automatic sync), for `app.link.Link`. The relay client takes and gives whole messages for it (`Client.bare`). No key, format or primitive is new.
- `web-demo/blood/web/far.blood`: `Ways`, the page's own devices by its bus as before, all others by the relay. `web-demo/page/link.js` opens the WebSockets.
  `demo.all.laptop.link(urls)` turns it on, `link([])` off; `linked` says `on` or `up`.
- The home relay is the first of the four to let the page in; iroh measures them, which a page could do only by asking hosts it has no other use for.
- **The network key** is made when linking is turned on, inside the module, and is wiped there when it is turned off. It is kept nowhere: after a reload the page has another
  address, and the others reach it again after its next code (the secrets session's word: a WebCrypto key that can't be exported lies readable in the browser's profile).
- One tab links at a time (`navigator.locks`).
- In all our apps: an address of iroh's alone (`vn...`) is kept as the released Apple app keeps it (`core/addresses.blood`). Without that our app did not find the page again
  after a silence. Decision 58's test said the opposite, from when iroh was out.

## RAN: the page and another device

Chromium, headless, the release build with its own security policy, four real iroh-relays on this machine under the public names (`checks/net/iroh/browser/pair.py`).

| the other device | what | runs | checks |
|---|---|---|---|
| our Linux app, its vault | the page is added by its code; an unlock each way; in each a login made on both sides; the relays say nothing for 70 s, and a login made meanwhile comes after | 2 | 94 of 94 |
| our Linux app, the page's vault | the same | 2 | 102 of 102 |
| the released v26.9 engine, its vault | the page is added; it scans the released one's code; a login each way, one changed there | 3 | 102 of 102 |
| our Linux app, by iroh's own public relays | as the first, without the silence | 1 | 39 of 39 |

In these counts: before linking is turned on there is no connection to port 443 from the machine, and after it there are. The released (Kotlin) engine scanning the page's
code does not get through, as read above; that is a check too.

Unit tests of `iroh_page` with a relay in memory: 9 of 9, a run with one packet in ten lost among them; 9 of 9 planted faults seen. The app's fast suite with the address rule: 787 of
787 (Linux, 0.0.23). The page's own suite with linking off: 658 good, 0 bad; it asks for nothing after loading. The module grows by 0.90 MB, 0.40 MB after gzip.

Not run: Firefox, Safari, a phone's browser; a page in the background, where browsers slow timers down; large files over the relay from a page; the released Apple app.
Not possible: devices on the same network, direct paths. Not built: tailcat in the page, which the released Android, Windows and Linux apps want before they can call it.

## On the build for a host of our own

`web-demo/out.py --host`, from the merged branch (module 10,109,440 bytes), as a visitor has it: loaded a second time, so that its service worker gives `worker.js` its policy; then the checkbox, which leads to `link.html`. Local relays, Chromium, Linux.

| Other device | Checks |
|---|---|
| Our app, its vault / the page's vault | 47 of 47 / 51 of 51 |
| The released app's engine | 34 of 34 |
| Our app, and the page without a service worker | 47 of 47 |

With linking off the page's worker was told to link all the same: no relay was reached and no connection opened.

**Mended**: turned on and off again before the tab lock was given, linking ended on. Now one is done after the other, an on looks again after the lock whether it is wanted, and an off waits until the lock is free, so that an on right after it is granted. `node checks/net/iroh/browser/link.mjs`: 11 checks, 9 of its first 10 red before. A browser that refuses the lock refuses linking.
