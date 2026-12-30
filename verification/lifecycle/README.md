# Vault session lifecycle

The [runner](run.sh) copies the original build43 vault package and runs [two finite graphs and two controls](session_tests.blood) with deterministic fixture entropy.

- The cache model reconstructs all eight subsets of two authenticated versions and a newer locked proposal. Its 56 edges read, replay or evict one record or attempt to open a modified record. It checks cache size, returned credentials, authentication flags and retained field times on the next edit. A control introduces an unrelated authenticated version while reading a proposal and must produce a violation.
- The isolation model creates the vault and its decoy, serializes and parses both public headers and opens the decoy from the parent. With the same entry ID in both sessions, it checks both allowed reads, both wrong-session reads and both evictions from four cache states, totaling 24 edges. A denied read must return Decrypt without changing the observed cache or the next edit's stamps.
- A separate test checks local storage, authored backup payloads and cosigner proofs in both directions. It also checks refusal of the parent vault as a decoy of the decoy.

Every graph edge starts with new deterministic sessions and a canonical prefix. Results apply to those representatives. The models do not verify process restart, actual slot persistence, volatile memory erasure or indistinguishability. See also [selective mirroring](../mirror/README.md) and [threshold recovery](../recovery/README.md).
