# The wasm app's network key: where it is in memory

2026-12-30, `vulti-wip/iroh-web` 7a5a63a09, module built here with 0.0.25 (`web-demo/build.sh`), run in node without a page and without a network.

`iroh-page/look.mjs` notes the random bytes that the module draws, the key among them, and looks for the key in all of the module's memory, stack included: as it is, in base64, and as the
two halves that Ed25519 makes of it. It plays the relays itself.

| Step | Places with the key |
|---|---|
| linking on | 2 |
| four WebSockets open, and each relay's question answered | 6 |
| one relay stays | 3 |
| a device dialled | 4 |
| it did not answer | 2 |
| **linking off** | **0**, in each of two rounds |
| the world closed | 0 |

The other forms were found at no step. Between steps each place is one that is in use: the node's, QUIC's, one for each relay, one for each dialled connection.
JavaScript gets no copy: `getRandomValues` writes into the module's memory.

Not looked at: a connection that was answered (its handshake signs with the key), the browser's own copies of the module's memory, and a trap while linking is on.

To run it: a copy of `web-demo/page` with the built `demo.wasm`, `machine.js` as `machine.mjs`, the `?v=` taken out of the imports, a `package.json` with `"type": "module"`, then
`node --import ./pre.mjs look.mjs ROUNDS`. The dialling needs one more export in `far.blood`, `vd_look_dial(world, device, address)`, which calls `Lane.dial`; without it that step is left out.
