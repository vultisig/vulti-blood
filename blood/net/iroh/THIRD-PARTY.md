# What in `blood/net/iroh` comes from others

An experiment: unaudited, nothing ships. Whoever would ship it has to carry these notices.

| What | From | Licence | Text |
|---|---|---|---|
| `quic/`, all of it but our changes | [deepso7/bquic](https://github.com/deepso7/bquic) at `fe89e48440800beaf375b17074bf560dd1ab2761`, Copyright (c) 2026 Deepso | MIT | `quic/LICENSE` |
| parts of `quic/tls` and `quic/aes.blood` | [Blood](https://github.com/anomalyco/blood) at `5bb951ca797fef0d9739e72dbc77c32522b5405b`, Copyright (c) 2026 Anomaly, by way of bquic | MIT | `quic/THIRD-PARTY-NOTICES.md`, which names the files |
| `relay/url.blood`, `relay/frames.blood`, and the vectors in `relay/relay_tests.blood` | [DwieDave/biroh](https://github.com/DwieDave/biroh) at `3765cccf297d17669d231ab065266584ecd7a9f0`, Copyright (c) 2026 DwieDave | MIT | `relay/LICENSE.biroh` |
| the same, by way of biroh: how the frames and the login are, and the vectors | [iroh](https://github.com/n0-computer/iroh) 1.7.0, Copyright 2025 N0, INC. | MIT or Apache-2.0, used under MIT | `relay/LICENSE.iroh` |

The rest of `relay/` and `link/` was written here, after RFC 6455 and the source of iroh and iroh-relay 1.7.0; `quic/iroh_timers.blood` after noq-proto 1.7.0's. Our changes to `quic/` are shown by `checks/net/iroh/changes.sh`.
