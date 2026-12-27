# What in `blood/net/iroh` comes from others

An experiment: unaudited, nothing ships. Whoever would ship it has to carry these notices.

| What | From | Licence | Text |
|---|---|---|---|
| `quic/`, all of it but our changes | [deepso7/bquic](https://github.com/deepso7/bquic) at `fe89e48440800beaf375b17074bf560dd1ab2761`, Copyright (c) 2026 Deepso | MIT | `quic/LICENSE` |
| parts of `quic/tls` and `quic/aes.blood` | [Blood](https://github.com/anomalyco/blood) at `5bb951ca797fef0d9739e72dbc77c32522b5405b`, Copyright (c) 2026 Anomaly, by way of bquic | MIT | `quic/THIRD-PARTY-NOTICES.md`, which names the files |

Our changes to `quic/` are shown by `checks/net/iroh/changes.sh`.
