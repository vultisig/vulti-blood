# iroh relay login parity

The original Rust [iroh-relay 1.7.0 client](https://github.com/n0-computer/iroh/blob/21eba9a79aacee3542db5ca2e820c8414e36f26f/iroh-relay/src/protos/handshake.rs#L370-L409) accepts a challenge, confirmation or denial after the upgrade. After answering a challenge, it accepts only confirmation or denial. Vulti's [Blood client](../../../blood/net/iroh/relay/client.blood) now follows this rule.

Before this correction the Blood client remained in the same login state after answering. The original comparison found precisely one disagreement in the decoded login decision table, tag 0 after a previous response. The in-memory client reproduced it for v1, v2 and v3. The corrected private Login state carries an answered bit. A second challenge fails before signing, the receive path closes the connection, and a subsequent confirmation cannot reopen it. Immediate confirmation without a challenge still works for the TLS exporter path. No public API changed.

## What the kernel checked

The [proof log](evidence/iroh_port.log) records 60 receipts, including seven total contracts with 57 verification conditions and three theorems. [Strict replay](evidence/iroh_port.recheck) checks all ten named results. All three modular call edges close in the same bundle.

* For every byte tag and both values of the answered bit, the two extracted decisions agree on signing a response, entering Up, reporting denial or rejecting the message. The two tag lists in Rust are read independently. The Blood decision uses the decoded challenge, confirmation and denial arms and the production repeat check.
* For versions 1 through 3 the implementations agree on whether to bind the relay URL to the signed challenge. Staging checks equality of both domain strings. This result concerns the choice of binding, assuming a usable canonical URL.
* The production `Client.is_up` declaration is checked on a projection of Client to its phase. The `Client.send` admission condition accepts precisely Up with a nonempty packet of at most 65,502 bytes. Length plus the 34-byte header fits in 65,536 bytes.
* The [transition model](transition.blood) begins after upgrade. States 0, 1, 2 and 3 denote fresh login, Up, closed and awaiting confirmation. For histories satisfying the [step postcondition](relay_spec.blood), closed is absorbing at every distance. An initially non-Up history with no confirmation never reaches Up. After any two consecutive steps the result cannot be state 3. Thus the only opportunity to answer a challenge is the first decoded relay message. WebSocket control frames are outside that sequence.

## Linkage and limits

[Staging](stage.py) checks the crate archive against a checksum taken from the iroh 1.7.0 Cargo.lock and [pins](pins.json) the revision, Rust files and complete relay package sources. It extracts Rust's allowed frame tags and version threshold, Blood's frame tags, repeat guard, binding test, phase, is_up and send guard. The action codes and mapping from accepted messages to next states are a reviewed translation. The translation treats payloads as decoded and assumes successful I/O and signing where requested. The send guard normalizes the two slice length queries. The proof excludes Rust compilation, byte decoding, malformed lengths, URL canonicalization, signature correctness, TLS exporter semantics, scheduling and network behavior.

[Runtime tests](test.log) execute the full relay package, then the relay test file extended with [two comparison tests](port_tests.blood) in a temporary workspace. The runs overlap. The comparisons cover all 256 tag bytes with representative payloads, with and without an earlier response on each of three versions (1,536 login cases), then every tag from Up and Over. Unknown tags use single-byte payloads. The tests run the real Blood receive and send paths against the extracted models in memory. The production regression also changes the second challenge bytes and checks that no second response is emitted.

## Reproduce

From this directory, use the configured Blood proof toolchain. Full runs read iroh-relay-1.7.0.crate from the local Cargo registry cache or IROH_RELAY_CRATE. Set BLOOD_NET to override the Blood v0.0.23 test executable. Replay needs only the stored certificate and checker.

```sh
./run.sh "$PROVER_ROOT" ../../..
./run.sh "$PROVER_ROOT" ../../.. --replay
./test.sh ../../..
```
