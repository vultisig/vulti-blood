# Offline node lifecycle

This is one component for the app-facing calls still open in
[stage 1](stage-1.md). It does not turn iroh on. The two integration patches
stay held. No Rust dependency or application package was added.

## Contract with the transport worker

A stateless caller can keep a copy of a `Node`. It refers to one connection
book via a typed `std.hot` handle. A ticket is internal to that node. Its
serial never wraps or goes to a second stream. Only the worker owns the
actual transport resources. No network identities, payloads or keys enter
the book.

1. Create a node with a connection limit chosen by the caller. A zero limit
   or exhausted handle store gives a closed node. Check `live()`.
2. For an outbound stream reserve a ticket via `dial(kind)`. Give the ticket
   to the worker. The worker calls `connected()` once the stream is usable.
   A late result after cancellation cannot claim a replacement stream.
   Wait using `wait_connected(ns)`.
3. For an incoming stream the worker calls `incoming(kind)` after setup.
   If no ticket is available the worker must discard that stream.
   `accept_for(ns, kind)` takes the oldest unclaimed stream of that kind.
   QR and sync can each queue up to 16 streams within the common limit.
   Accept never takes a dial.
4. A zero budget polls once. Expiry or task cancellation returns
   `Interrupted`. It does not close the ticket. A caller abandoning a dial
   must still close it. A waiter woken by another ticket's transition
   checks its own state and the remaining monotonic budget.
5. `close()` retires one ticket. `end()` retires the node, wakes waiters
   and returns every remaining ticket for disposal. Only the winning
   close or end owns cleanup for each ticket. Calls after end observe
   closed state. Never perform I/O or callbacks while holding the book.

The booking and acceptance scans are linear in outstanding streams. The
limit bounds metadata per node. The flag is shared by all waiters, so a
busy node can wake unrelated callers. No throughput claim is made.

## Using the worker adapter

Supply a `Worker` to `start(limit)` and use `shut(n)` for cleanup. The
adapter owns the low-level close and end calls in this mode. A failed
launch also runs shutdown so the worker can reclaim partial state.
`network_changed(n)` only dispatches for a live node.

`connect(n, peer, kind, ns)` counts time spent starting the dial against
its wait budget and discards a failed or interrupted dial. For asynchronous
use, `begin` returns a ticket for `wait_connected` and `disconnect`.
The latter also disposes of an open stream. Only open tickets dispatch
`read`, `write`, `direct` and `finish`. Finish gives the worker five seconds
and permanently closes the write side, leaving reads available.

The worker must copy any peer or buffer data it needs after a callback
returns. It must serialize stream operations, check for stale tickets and
reject operations racing a close or stop. Callbacks run outside the book
lease. The fake worker counts calls and uses synthetic bytes only.

## Scope of the checks

See [offline node tests](../../../checks/net/iroh/README.md#offline-node-tests).
Cases include out-of-order closure, queue order, cross-node isolation,
1,024 slot reuses, 64 shutdown races, task cancellation, multiple waiters
and late completions. The negative harness changes disposable source
copies and requires tests to execute and fail. A compiler rejection does
not count as detection.

Still pending are the exact app interface, address handling, a concrete
transport worker, socket and relay management, real stream I/O and
cross-platform tests. These cases do not
exercise a network, an app, a vault or cryptography.

## Local Linux x86-64 results

At the lifecycle-only checkpoint c7bd5ea3, Blood 0.0.23 with the e83a66ea std store and Blood 0.0.25 from f81cf33e
with its own store each ran the standalone package in debug and release.
All four runs gave the following line.

    ok listed=0 picked=12 executed=12 passed=12 failed=0 skipped=0 refused=0

The cloud 0.0.25 executable differs in SHA-256 from the earlier compiler
report. These are local package test results only. The compiler hash gate
is still outstanding.

On 0.0.23 the harness caught seven of seven broken copies. Out of 12 tests,
the wrong arrival order failed two, a repeated dial completion one,
a missed change notification four, a missed shutdown wake three,
ignored cancellation one, expiry reported as shutdown three and the
wrong connection bound one. No compiler refusal counted toward the total.

With the worker adapter, a standalone copy on 0.0.25 (f81cf33e, one job)
gave this result in both debug and release.

    ok listed=0 picked=18 executed=18 passed=18 failed=0 skipped=0 refused=0

The six added tests cover queue isolation and limits, half-close and
dispatch, expired dial cleanup and shutdown, refused launches, refused
dials and excessive read counts. All seven mutation edits still have
unique targets. The mutation runs above predate the adapter.

Pending on Mac after app integration is authorized are the shim comparison
and app checks for both stream kinds, direct and relayed paths, cancellation,
network changes and shutdown. No live or platform parity claim is made.
