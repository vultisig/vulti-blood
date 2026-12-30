# Offline node lifecycle

**2026-12-30:** the package `iroh/server`, `stream/frame_port`, the runner, source and worker of `stream`, and the checks `server`, `endpoint` and
`frame-abi` that this journal speaks of are gone. The app's calls are in `iroh/app` (`app.md`), and the rules for automatic sync in `road/auto`. The
code as it last was: `e1ff0590`. For stage 2, `server/client.blood` and `server/server.blood` there show QUIC over a UDP socket of our own; `iroh/datagram`,
which they stand on, is still here.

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

## Road contract check

The held `Second` interface has 16 methods counting `there()`. The
standalone test service declares the 14 that take and return no key
material. `node-contract.py` compares their declarations with the held
source read-only. The patch is never applied. The test layer has no
fields and uses a synthetic worker. This checks declarations and selected
call sequences in isolation. It does not compile the app or the full
service.

| Methods | What runs here |
| --- | --- |
| `there`, `address` | Test-only answers for availability and a synthetic address, empty after end. |
| `open`, `close`, `end` | Typed registry lease, retirement, and disposal of nodes and their streams. |
| `changed` | Dispatch to the synthetic worker for a live node. |
| `stopper`, `cancel`, `dial` | Cancellation before and during a dial, conversion of milliseconds to nanoseconds with saturation, and handoff of a connected ticket to a separate stream handle. |
| `accept` | Kind selection, waiting and node end. |
| `read`, `write`, `finish`, `is_direct` | Resolve app handles and dispatch synthetic stream operations. |
| `key`, `start` | Excluded. Tests attach a synthetic node directly. |

The registry issues monotonically increasing handles local to one open
instance. A caller must pair each handle with its own instance. Stream
handles and stop tokens are separate. After a successful dial the caller
ends the token without ending the stream. Ending the parent node removes
its streams and pending dials, then releases the registry lease before
worker cleanup. The worker must tolerate cancellation arriving immediately
before a pending dial reaches it. An attached node belongs exclusively to
one registry. The fixture deliberately omits real discovery, endpoint
identity, transport configuration, network change effects and I/O.

On disposable copies the signature checker caught all three edits to the
test declarations (32-bit dial deadline, immutable read buffer and renamed
end method). Each was rejected with exit status 1. The unmodified set of
14 passed. This is a source comparison only.

The standalone Linux suite including the contract fixture ran on 0.0.25
(f81cf33e, one job). Debug and release each reported

    ok listed=0 picked=22 executed=22 passed=22 failed=0 skipped=0 refused=0

All four added tests run against the stateless fixture. These checks do
not measure speed, live transport behavior or Mac parity. The concrete
worker and the two excluded methods remain outstanding.

## App stream dispatch and in-memory I/O

The stream methods in `io.blood` now resolve the app handle and call the
worker outside the registry lease. A read maps an absent or stale stream
to -1, a worker EOF to 0 and data to its count. A write forwards the
worker's all-or-failure answer. Finish closes only the write side.

The existing fake worker can echo up to eight synthetic bytes per ticket
for these checks. It copies on write and rejects an overflow as a whole.
The tests change the source after writing, drain eight bytes in reads of
3, 3 and 2, verify the untouched output suffix and EOF, then check the
error on a retired handle. Two other streams are interleaved and closed
with unread bytes. The fake must have no streams left and exactly two
discards after repeated shutdown. This bounded test echo exercises neither
a real worker's blocking behavior nor network flow control.

At 1dfdea03 a regression check for attaching the same node twice failed
on Linux, with the following output.

    2 != 0
    listed=0 picked=23 executed=23 passed=22 failed=1 skipped=0 refused=0

A second handle to the same node could leave a stale registration on
retirement. Attachment now refuses closed nodes and duplicates in the same
registry. Callers still own the obligation to transfer a fresh node once,
without racing another attachment or close.

After the fix and the two echo cases, the Linux standalone package on
0.0.25 (f81cf33e, one job) reported the same result in debug and release.

    ok listed=0 picked=25 executed=25 passed=25 failed=0 skipped=0 refused=0

The declaration comparison again accepted all 14 non-key signatures.

## Worker boundary review

**Lifetime.** Registry removal wins before worker disposal. A callback
that already copied a ticket can race a later disconnect. The concrete
worker must serialize lookup, registration and removal in its own stream
table. Check liveness during admission, including a dial cancelled between
arming its stopper and reaching the worker. Never create a stream for an
already discarded ticket. An incoming offer can wake an accept caller
before the worker returns from `incoming`. Register the returned ticket
before allowing I/O dispatch to proceed. Release table locks before any
blocking transport operation. Handle shutdown without waiting for a
blocked caller to give up a lock.

**Dispatch.** A caller may finish while a prior write is still queued.
Order that write before the half-close, reject later writes, and allow
the read side to drain. Keep end, cancel and stop independent of full
data queues. An interrupted read or write must return on stream disposal.
The current echo only answers synchronously. Test the real worker with a
blocked reader, blocked writer and concurrent end, then verify that no
task, buffer or stream remains.

**Backpressure.** The node limits outstanding tickets and the two incoming
queues. It does not limit transport bytes or unarmed cancellation tokens.
End every unused stopper. Bound buffered bytes per stream and across the
worker, reserve capacity for shutdown notifications, and make the worker
deliver all accepted write bytes in order or report failure. Verify
partial transport progress, slow readers, peer EOF after an unread
suffix, saturation of both incoming queues and recovery after pressure
drops. The eight-byte echo limit is a test fixture only.

**Remaining integration.** Supply a concrete worker with the existing
transport APIs, its event loop, peer and relay selection, a changing
address snapshot and network-change handling. Keep endpoint setup
outside this package. After the held interface is released for integration,
bind the stateless service, run the road comparison with deliberately
broken copies, then the Mac harness and app checks for both stream kinds,
direct and relayed paths, network changes, cancellation and shutdown.
Live transport, app compatibility and performance remain unverified.

### Deadline regression

At 622d7216 dispatch could exhaust a positive dial budget and turn it
into an immediate poll, accepting a late success. The fake worker delayed
completion for 5 ms on a 1 ms budget. The direct and app paths both failed
their new tests on the old code. The app path returned handle 3.

    3 != 0
    listed=0 picked=27 executed=27 passed=25 failed=2 skipped=0 refused=0

Both paths now distinguish an explicit zero-time poll from an expired
positive budget, including elapsed dispatch time. The app checks the
budget again after claiming the registry for publication. The regression
tests verify disposal and immediate reuse of the one available slot.

The fixed package on Linux, 0.0.25 (f81cf33e) with one job, reported
the same result in debug and release. Each run started with anonymous
memory below 9 GiB.

    ok listed=0 picked=27 executed=27 passed=27 failed=0 skipped=0 refused=0

## Bounded outbound dispatch

`Outbox` is owned by one worker. It has explicit stream, per-stream byte
and aggregate byte limits. Register each validated ticket once and
serialize all queue access with the worker's stream table. Each offer
copies the entire input or leaves the queue unchanged. `Full` can clear
when another write progresses. `TooLarge` needs smaller submissions.
`Closed` indicates a missing or sealed stream.

A dispatch copies a prefix and assigns it a sequence number. Release
the worker lock before passing the bytes to the transport. At most one
batch per stream may be pending. Complete it on the same outbox with the
actual byte count. A zero-byte completion permits retry after a writable
notification. A partial completion preserves the suffix ahead of newer
bytes. The queue charges dispatched bytes until acknowledged. It rejects
duplicate, stale and oversized acknowledgments. The worker must discard
the stream on a fatal error and release its batch copy.

Seal prevents new writes without using data capacity. Take the finish
request once after all data has drained. Discard immediately releases
the queue's byte charges even with a dispatch outstanding. The byte
limits measure queued payload, excluding deque allocation overhead,
caller buffers and the bounded dispatch copies. Do not retain old batches
after completion or cancellation.

The synthetic echo now uses the package queue. Its four stream slots,
eight bytes per stream and twelve bytes total are fixture settings. Real
transport limits, byte chunking for large writes, writable notifications,
fair scheduling, cancellation of blocked tasks and inbound byte limits
remain worker responsibilities. No endpoint or relay runs in these tests.

### Linux results

Initial compile attempts refused the new tests for a borrowed deque byte,
a fallible removal and an untyped empty vector. The two intermediate
reports were

    listed=0 picked=29 executed=27 passed=27 failed=0 skipped=0 refused=2
    listed=0 picked=30 executed=17 passed=17 failed=0 skipped=0 refused=13

After correcting these, the standalone package on 0.0.25 (f81cf33e, one
job) gave this result in both debug and release.

    ok listed=0 picked=30 executed=30 passed=30 failed=0 skipped=0 refused=0

The three new tests cover stalled and partial writes, duplicate and stale
acknowledgments, oversize refusal, isolation, shutdown under pressure and
aggregate capacity recovery through the app-facing calls. All 14 selected
non-key signatures still passed the source comparison.

## Inbound buffering and round-robin dispatch

`Inbox` has its own stream count and per-stream and aggregate byte
budgets. Call `allowance` before a transport read. A zero allowance
means wait for a consumer. A missing allowance means a closed receive
side. Retain any input rejected after an unlock and retry when room is
available. Never discard it silently. A worker can record peer EOF at
capacity. Polling drains the buffered suffix before reporting `End`.
`Pending` needs a wake or timeout. Discard reclaims queued bytes and
makes subsequent reads report `Closed`.

`Outbox.next_batch` grants one byte quantum at a time in round-robin
order across eligible streams. A pending dispatch or explicitly paused
stream is skipped. Pause a stream when the transport blocks and resume
it on a writable event. No eligible stream returns no batch after a
single pass. The cursor tracks the next slot through removal. The worker
still handles finish and discard independently from data readiness.

Three added tests exercise a slow reader, aggregate pressure, EOF while
full, stale reads, blocked writers, interleaved completions and removal.
Two tasks sharing a mutex each made 64 one-byte exchanges on different
streams beside an unread full stream. The fake echo routes app reads
through both queues. The fixture can drain synchronously. Real worker
wakeups, blocked I/O cancellation, transport event integration and
throughput measurements remain outstanding. Queue fairness applies to
eligible writes. Receive budgets do not reserve capacity for every stream.

The integrated Linux standalone package on 0.0.25 (f81cf33e) gave the
following result in both debug and release. Each run used one job and
started below 11 GiB anonymous memory.

    ok listed=0 picked=33 executed=33 passed=33 failed=0 skipped=0 refused=0

The source comparison again matched all 14 selected non-key signatures.

## Blocking queue operations

`Pump` owns one node's inbox and outbox behind a typed shared handle.
Registration checks the ticket against that node while holding the
worker lease. Never call the pump with a node lease held. Close the
ticket before the worker's discard callback, and retain the original
pump and ticket in callbacks. Stopping the worker retires its handle
and signals every registered waiter. A replacement worker must receive
a new pump.

A read waits for data, EOF or closure. A producer can wait for room
on either side. Dispatch waits for eligible data. Each waiter shares
the change flag under the same lease used to observe a blocked queue.
It then releases the lease before parking. A change rotates the flag
and signals the old one after the lease is restored. Waiters recheck
the queue against their original monotonic budget. Zero polls once.
Timeout or cancellation returns pending on read, full on offer and no
batch on dispatch. A timer bounds parking, not the duration of a
scheduler stall.

A zero-byte completion pauses its ticket. Arm a writable notification
after recording that completion, with an immediate readiness recheck
to avoid losing an edge. A later writable callback resumes dispatch.
A producer blocked on a full queue wakes on actual byte progress or
discard. Callback code must never wait for room on the same thread
that needs to drain the queue. Use zero-time offers there and preserve
the refused data for retry.

This primitive is tested standalone. The concrete worker still needs
to connect the pump to its event loop, register incoming tickets before
the first app read, propagate half-close after pending writes, chunk
oversized writes, terminate blocked transport operations and join its
tasks. The fake app service still uses the synchronous queue fixture.
No socket, relay or real app is exercised.

The four additional cases observe actual waiter enrollment before
triggering callbacks. They check input, EOF and space notifications,
zero progress followed by writable and successful completion, discard
and stop, stale callbacks, zero polls and cancellation. On Linux with
0.0.25 (f81cf33e, one job), debug and release both reported

    ok listed=0 picked=37 executed=37 passed=37 failed=0 skipped=0 refused=0

The source comparison still matched the 14 selected non-key declarations.

## Pump integration through app handles

The `PumpFixture` test layer now implements the worker callbacks for an
already configured synthetic node. The app handle functions perform the
dial, stream reads and writes, half-close and shutdown. Tests drive the
transport side explicitly. The synchronous echo fixture remains for its
existing failure cases.

`Pump.write_all` reserves one writer per ticket across chunks. Under the
queue lease it admits at most the remaining per-stream and aggregate
capacity, then releases the lease before waiting. Other tickets can
continue. A partial timeout removes both queues for that ticket. The
worker must close the broken transport stream, because a prefix may
already have reached the peer. A timeout before any data was accepted
releases the writer reservation.

`Pump.finish` queues a half-close. It prevents a new writer from starting
but lets the reserved writer finish submitting its chunks. A worker
driving `next_work` sees exactly one finish request once every byte has
been acknowledged. It must perform the actual transport half-close and
handle its completion or timeout. The read half remains open. Use
`next_work` for a worker handling both data and finish events.
`next_batch` alone only sees data.

These tests use a synthetic node and a bounded wait in the worker
fixture. The production event loop, incoming transport admission, real
half-close callbacks and failure handling, endpoint setup, held app
binding, Mac checks and performance comparisons remain outstanding.

The new integration checks send eight bytes through a three-byte queue
with a two-byte dispatch quantum. They request finish while the writer
is blocked, drain and verify all bytes, observe one finish, then read
through peer EOF. Further cases close the app while a writer is parked,
reject a late completion and prevent retry after a partial timeout.
Debug and release each reported the following result on standalone
Linux 0.0.25 (f81cf33e, one job).

    ok listed=0 picked=40 executed=40 passed=40 failed=0 skipped=0 refused=0

The comparison of 14 non-key declarations also passed.

## Stream adapter

The separate `iroh_stream` package calls the existing Blood QUIC
connection's `write`, `writable`, `read` and `finish` methods. A binding
associates one pump ticket with an already established stream. Its owner
must route work to the matching connection and stream and serialize
transport callbacks with removal. The adapter neither constructs nor
owns a connection.

On outbound work the owner calls `send` with the original dispatch.
After a short write only the accepted prefix is acknowledged. Continue
until zero progress, then wait for the stream's writable event. A stale
or replayed dispatch is rejected before writing. Pass the finish event
to `finish` once all bytes have drained.

On readable events the single input producer checks available inbox room
before consuming bytes. Retry while progress continues. On a full inbox
schedule a retry when the consumer drains it, even without another
readable event. Only a separate task may block on `receive_room`.
The final payload enters the inbox before EOF. A terminal error closes
the ticket and discards queues. The transport owner must dispose of the
underlying stream.

The [isolated harness](../../../checks/net/iroh/README.md#isolated-stream-adapter)
compares the four method declarations with the repository source, then
executes the adapter against a synthetic linear connection. The first
compile rejected construction of a linear fixture outside its namespace.

    listed=0 picked=3 executed=0 passed=0 failed=0 skipped=0 refused=3

Moving construction into the fixture package resolved the refusal.
The three tests cover short writes, a zero-progress pause and resume,
stale completion rejection, one finish, bounded reads, EOF and reset.
Both Linux 0.0.25 runs (debug and release, one job) gave

    ok listed=0 picked=3 executed=3 passed=3 failed=0 skipped=0 refused=0

This is a declaration check and synthetic execution. Compilation against
the actual bquic dependency graph, a real connection owner and event
routing, live and platform checks and the held app integration remain
outstanding.

The updated node package also passed all 40 tests separately in debug
and release. Both runs reported

    ok listed=0 picked=40 executed=40 passed=40 failed=0 skipped=0 refused=0

### Per-connection event routing

`Routes` maps tickets to established streams on one connection. Use
one table per connection because different connections may reuse the
same stream number. The worker must choose the owning table by ticket
before consuming outbound work. Only register each ticket on one
connection. The table rejects duplicate local tickets and stream numbers.
On removal the ticket closes and its pump buffers are discarded.

A `Readable` event marks the stream for an input turn. The mark survives
a full inbox. Retry after a consumer wake without waiting for another
transport edge. Input advances by one quantum per call and rotates to
the next eligible stream. A `Writable` event checks actual capacity
before resuming the matching ticket. A `Closed` event retires only
that connection's routes. Other events go back to the caller.

The synthetic harness compares three event variants in addition to
the four methods. The two added tests exercise the same stream number
on independent connections, duplicate rejection, retained readability
after backpressure, routing of send and finish, and a writable wake.
The first build needed an explicit result type for an enum branch.

    listed=0 picked=5 executed=4 passed=4 failed=0 skipped=0 refused=2

After the type annotation, debug and release on Linux 0.0.25 each gave

    ok listed=0 picked=5 executed=5 passed=5 failed=0 skipped=0 refused=0

The node package was unchanged from the separate 40-test run above.
The worker owner, mapping of new incoming streams, live callback and
connection disposal checks and a build with the real dependency graph
are still pending. No live transport or app parity claim is made.

### Incoming stream publication

For an established incoming stream whose kind is known, call
`Routes.incoming`. The node reserves a slot against both the total
limit and the per-kind queue limit, without exposing a ticket to an
acceptor. The worker registers its pump and route before publishing
the ticket and waking waiters. A rejected registration frees the slot.
A shutdown that wins before publication prevents the late offer.
The owner must still dispose of a rejected transport stream. The
lower-level `Node.incoming` only offers a ticket and is suitable for
the standalone lifecycle fixtures.

The node test checks the 16-slot limit including reservations, absence
of an early notification, exactly one successful publication and
rejection after shutdown. The adapter test checks rollback at pump
capacity, duplicate rejection and data buffered before app acceptance.

Separate node and stream runs on Linux 0.0.25 reported the following
results in both debug and release, one job at a time.

    ok listed=0 picked=41 executed=41 passed=41 failed=0 skipped=0 refused=0
    ok listed=0 picked=6 executed=6 passed=6 failed=0 skipped=0 refused=0

Both suites continue to use synthetic data. Real transport ownership,
connection setup and stream classification are outside these tests.

### Real bquic source check

The adapter now passes an offline source check against the repository's
actual bquic dependency graph on Linux. See the [repeatable source
check](../../../checks/net/iroh/README.md#check-the-real-stream-dependencies-on-linux).
This supersedes the source-check gap above. Building or linking a
transport, executing real QUIC calls, connecting to an endpoint and
running app and platform checks remain unverified.

The initial attempt with unchanged workspace metadata reported

    error: package.lock: external dependency 'verify' in package 'bquic' (blood/net/iroh/quic/package.blood) needs blood pkg lock

The offline lock command reported an unavailable Git mirror. Following
the local staging approach, the disposable bquic manifest resolves its
test-only `verify` dependency from the fork's local f81cf33e archive.
A recursive comparison confirmed identical node, stream, TLS, ML-KEM
and QUIC source files, apart from that one test-dependency line in the
temporary manifest. No repository dependency or adapter change was
needed. With one compiler job, `blood check blood/net/iroh/stream/
--all-errors` exited 0.

    blood 0.0.25 (store vintage #e480e909)
    ok: check

For a negative control only the adapter in a separate temporary copy
was changed. Replacing its call to `finish` with `finish_missing`
made the same source check exit 1 with one definition refused.

    [check] rejected dot_call: no method `.finish_missing` on `bquic.Connection` (iroh_stream.Binding.finish) at blood/net/iroh/stream/stream.blood:50:5 (expr 20)

### Real stream types in a linked Linux executable

The [offline smoke test](../../../checks/net/iroh/README.md#link-and-run-the-offline-stream-smoke-test)
builds and runs against the real source graph with one extra helper
in the temporary bquic namespace. It constructs only stream identifiers
0 and 1, without a connection. The first compile rejected the test's
unparenthesized enum comparison. Parenthesizing the variant fixed it.

On Linux x86-64, Blood 0.0.25 with store #e480e909 built and linked the
development executable with symbols (2,701,880 bytes). The initial run
and repeat both exited 0. The symbol table included bquic's Stream.id,
Stream.dir and Stream.initiator, and the adapter's Routes.bind,
Routes.incoming and Routes.remove. The program exercised an Opened
event, incoming registration, an outgoing route, local dispatch and
finish, and ticket teardown. This supersedes the link gap for those
paths. It does not link or exercise connection I/O, endpoints, crypto,
a real transport worker or the app.

### Outgoing stream publication

For a pending dial register the ticket with its pump at worker start,
then pass the selected bidirectional stream to `Routes.outgoing`.
This inserts the route before publishing dial success. If a concurrent
close wins, registration removes the unpublished route. On refusal
the owner still needs to dispose of the transport stream and release
any pending ticket it owns. A duplicate must not retire a successful
earlier route. `Routes.bind` remains available for an already open ticket.
All three route admission paths reject unidirectional streams.

The additional synthetic test exercises missing pump registration,
a wrong direction, duplicate stream and ticket rejection, cancellation,
and immediate output after publication. On Linux 0.0.25, both debug
and release reported

    ok listed=0 picked=7 executed=7 passed=7 failed=0 skipped=0 refused=0

The real dependency source check passed again. The revised development
smoke executable now uses `Routes.outgoing` for its pending ticket,
built and linked successfully, and exited 0 on both the initial and
repeat runs. Its symbol table includes `Routes.outgoing`. No connection
or network traffic was involved. The 41 node tests were unchanged.

### Bounded worker turns

`Driver.drive` coordinates stream events for the worker's list of
linear peers. Create each peer with the same driver and use one pump
per worker. Each pass selects one outbound quantum by ticket, polls
one connection event per peer and gives each connection an input
turn. Input keeps its per-stream round-robin cursor. The worker never
parks while holding the connections.

Handle the result before mutating the peer list.

- `Owner` returns an event and its peer index. This includes stream
  opening and connection closure. Closure has already retired local
  routes. A peer can be detached before closure to retire its routes
  and hand the connection back for disposal.
- `Unrouted` hands back the original work. Its dispatch can still
  be charged. Route it or dispose of the failed stream explicitly.
- `Failed` identifies a connection needing owner attention.
- `Backpressure` needs a consumer or another external event. `Idle`
  means no more stream work is currently available. `Budget` yields
  control to the owner. `Stopped` signals a retired pump.

The owner still needs to handle connection setup and stream
classification, deadlines, packet I/O, disposal and external wake
sources. The driver only orchestrates stream work.

The real graph passed the source check on 0.0.25. The isolated
harness now compares five connection methods including `event`, and
four event variants. The new tests exercise two peers with the same
stream number, retained input under pressure, peer closure, balanced
event delivery, paused writes, failed and unrouted work. Both debug
and release with synthetic linear connections reported

    ok listed=0 picked=10 executed=10 passed=10 failed=0 skipped=0 refused=0

No actual connection was created. The earlier linked identifier smoke
did not execute this event loop. The node package was unchanged.

### App calls through the driver

The stateless `iroh_stream.PumpWorker` layer now supplies the existing
`iroh_node.Worker` interface. The `Owner` service provides the node to
pump lookup, launch, asynchronous dial scheduling, network-change and
path information, stream cleanup and stop. Lookup must remain valid
through shutdown. A cancelled dial may disappear between pump registration
and owner dispatch. The owner must validate it before resource creation.
Use `Routes.outgoing` to publish success. The transport still owns
completion of a queued half-close, including the five-second deadline.

An owner can arm a pump signal before driving the connection loop. If
the driver returns idle, a write or consumer wake between its last check
and parking stays visible. Always consume the linear signal, using a
zero-duration wait when proceeding immediately. Integrating transport
readiness, deadlines and this notification with the host poller remains
the concrete owner's responsibility.

The synthetic owner tests drive the app handle API through this layer,
the pump, the driver and a synthetic connection. They cover an initially
blocked writer, a writable event, half-close after drain, retained input
through backpressure, EOF, four refused dials before success, peer closure
and node shutdown. The node suite adds a check for a notification in
the gap between polling and waiting. These tests still use no endpoint
or identity and do not enable the held app binding.

Linux 0.0.25 with one job gave the following results for the node and
stream packages, each in both debug and release.

    ok listed=0 picked=42 executed=42 passed=42 failed=0 skipped=0 refused=0
    ok listed=0 picked=12 executed=12 passed=12 failed=0 skipped=0 refused=0

The stream package passed the real dependency source check, and all
14 selected non-key app declarations matched. No live I/O was tested.

### Bounded transport owner queue

`QueuedOwner(hub)` supplies the node registry and asynchronous control
callbacks required by `PumpWorker`. Both layers can be provided in each
task with a copy of the same hub handle. The hub limits node count, queue
slots and peer string length. Each node has a separate pump and pending
dial queue. Retained peer addresses are copied before the callback returns.
Use deployment-specific limits. The small limits in the tests are fixtures.

Arm the node's pump before polling `Hub.next` and the driver. A dial
command transfers the pending request to the task responsible for that
node. Recheck `Pump.registered` before starting work. Complete a successful
dial through `Routes.outgoing` and update the direct-path flag through
`Pump.path` on actual path changes. Registration can race cancellation.
The route publication check remains necessary.

A cancellation removes a queued request before dispatch. For work already
handed off, a refresh with the retirement flag asks the owner to cancel
stale attempts and call `Routes.sweep` on each connection. It returns the
stream numbers that need transport cleanup. Network changes and retirement
signals are coalesced outside dial capacity. Refreshes and dials alternate
when both are ready. Stop invalidates the pump, releases waiters and
removes the node. Close the app's nodes before closing the hub.

One new test forks an app dial and wakes the worker to claim its queued
request. The synthetic connection then completes a write, a read and a
route sweep. The other test checks node and peer length limits, cancellation
before dispatch, coalescing, fairness and reuse after node shutdown.
The first source check refused the borrowed limits record with
`moved_read_param`. Marking the numeric record copyable resolved it.

The concrete task launcher, connection establishment, system event polling,
network path monitoring and endpoint disposal still require runtime wiring.
These tests use only synthetic addresses and connections.

Linux 0.0.25 with one compiler job reported the following results in
both debug and release. The actual dependency graph passed the stream
source check, and 14 selected non-key signatures matched.

    ok listed=0 picked=42 executed=42 passed=42 failed=0 skipped=0 refused=0
    ok listed=0 picked=14 executed=14 passed=14 failed=0 skipped=0 refused=0

## Bounded transport task

A structured task can call `Hub.claim` once per launched node and consume
the resulting linear `Runner` with `run(idle_ns)`. The caller owns the task
scope and join. The task arms the pump before checking commands, polls
each peer, then gives the driver a bounded number of passes. A dial that
arrives before a queued retirement refresh can still reclaim a retired
peer's slot. Failed admissions return queue capacity before waking the
caller. The runner retires the node and disposes of its connections on
shutdown, idle timeout, cancellation while parked or unrouted output.

The offline `Transport` layer supplies prepared peers only. It uses one
connection per stream and rejects requests without a ready connection.
The runtime still needs asynchronous connection establishment, incoming
stream admission, external timer and network wakeups, endpoint disposal
and a task scope wired into node startup. The runner has no socket access.

The new tests fork a worker, reject an unavailable peer, reuse a single
slot for two app dials, check one-byte reads, refuse a duplicate worker,
close the app and join the task. A separate test checks zero budget and
idle shutdown. An initial run passed 15 of 16 tests because the fixture
reused a stopper consumed by the failed dial. The retry now uses a valid
stopper.

Linux Blood 0.0.25 (store #e480e909) passed the offline real bquic source
check. The contract gate matched 14 of 16 signatures with key and start
excluded. The synthetic stream tests reported the same result in debug
and release with a single compiler job.

    ok listed=0 picked=16 executed=16 passed=16 failed=0 skipped=0 refused=0

## Cancellation during sustained work

A cancelled native task scope previously left the runner processing more
events while every turn was busy. The zero-time wait used for busy turns
cannot distinguish cancellation from a poll that found nothing. The
runner now checks `std.tasks.scope_cancelled()` before each bounded turn.
This lets an in-progress turn finish before the normal shutdown path
retires the node and disposes of peers. Callbacks must remain nonblocking.
This check applies to native task scopes. It always returns false outside
a scope and under the BIR VM.

The synthetic regression replenishes a connection's event queue on every
turn, cancels on turn three and checks disposal on that same turn. It also
checks ticket retirement and hub closure. The compiler refused the first
fixture's call to `scope_token()` outside a lexical scope. The test now
passes that scope's token to the transport layer.

Linux Blood 0.0.25 (store #e480e909), one job, passed the offline real
bquic source check. Native debug and release each reported the following.

    ok listed=0 picked=17 executed=17 passed=17 failed=0 skipped=0 refused=0

## Incoming admission for prepared peers

A nonblocking `Transport.incoming(node)` can now supply one established
connection, bidirectional stream and owner-selected kind. The runner checks
for a live node and a free peer slot after processing a command. It takes
at most one offer per turn. The existing `Routes.incoming` registers the
queues and route before publishing the ticket to `app_accept`. Rejected
peers are detached and disposed of immediately. The runner's admitted
count includes both incoming and outgoing peers.

The synthetic test offers an invalid unidirectional stream, then Sync and
QR on separate connections through a single slot. It checks both reads,
disposal before the next offer, three disposals in total, two successful
admissions and closure on app shutdown. The owner still needs to bound
its own queue and wake the pump when a prepared peer becomes available.
Production connection establishment, stream classification and multiple
streams per connection remain outside this step.

Linux Blood 0.0.25 (store #e480e909) passed the offline real bquic source
check. Single-job synthetic debug and release each reported the following.

    ok listed=0 picked=18 executed=18 passed=18 failed=0 skipped=0 refused=0

## Two-app offline loopback

The transport now receives the outgoing ticket's kind in `prepared` and
can flush connection output after each driver turn before the runner
parks. In particular, a finish without payload can reach the other side
without waiting for another local app call. A flush callback may request
another immediate turn when it still has runnable work.

The initial synthetic loopback used two app registries, two nodes and two
worker tasks. The backpressure test below extends this exchange.
Only the dial creates an incoming offer. The peer wakes on that
offer, accepts the supplied Sync kind and reads three bytes across a
two-byte queue. The dialer finishes, the accepting app observes EOF,
then writes two reply bytes and finishes. The dialer reads the reply and
EOF. Both tasks join, both connections are released and the hub closes.
The fixture keeps an empty, still-open input distinct from EOF. The first
version granted eight bytes of capacity per direction for one exchange.

This exercises the app calls and worker path with an in-memory substitute
for the connection. It does not exercise real connection establishment,
network routing, endpoint timers or real app startup.

Linux Blood 0.0.25 (store #e480e909) passed the offline real bquic source
check. Synthetic debug and release each passed with one compiler job.

    ok listed=0 picked=19 executed=19 passed=19 failed=0 skipped=0 refused=0

## Reclaiming a peer after its last route disappears

A writable failure could remove a route inside the driver while the
runner still held the connection. With one slot, the next offer never
reached the app. The regression now accepts a QR peer, triggers its
writable failure, then accepts and reads a Sync peer and a replacement
QR peer. It also checks disposal of the initial invalid offer. The
runner drops peers with no routes before flushing or parking.

An early fixture attempted the failure before the app accepted the
ticket. The corrected regression signals readiness after accept. It
reproduced the stalled slot on the previous runner (18/19) and passed
after the fix (19/19 native debug on Linux Blood 0.0.25).

## Unchanged QUIC buffers in the two-app loopback

The isolated gate now stages four existing bquic files unchanged.
`stream.blood` supplies stream identifiers and direction checks for all
tests. The two-app fixture uses client bidirectional stream 0, queues
bytes in `send_buffer.blood`, takes one-byte ranges from the ring in
`byte_range.blood`, and delivers them to `reassembly.blood` for ordered
reads. The fixture acknowledges delivered ranges locally. Only synthetic
application bytes enter the buffers.

The connection, offer delivery, acknowledgements, event queue and EOF
remain synthetic. A full connection is outside this offline boundary.
`blood/net/iroh/quic/connection.blood` exposes `Connection.client` at
line 267 with a seed and handshake setup. Its private `new_connection`
at line 311 requires a handshake and initial keys. There is no public
constructor for a key-free established connection. This test does not
run protocol packets, TLS, identities, sockets or an endpoint.

The first stage refused a lane literal across a package boundary. A
fixture-local constructor keeps its fields private.

Both staged copies of all four files matched the checked-in source byte
for byte. Linux Blood 0.0.25 (store #e480e909) passed the full offline
source graph check. The contract gate matched 14 of 16 signatures,
excluding key and start. Debug and release each reported the following.

    ok listed=0 picked=19 executed=19 passed=19 failed=0 skipped=0 refused=0

## End-to-end backpressure in the offline fixture

The current loopback grants one byte of transport credit per direction.
The receiver returns credit only after its worker has copied that byte
into the two-byte app queue. The peer sees a writable event and can then
retry. The test forks one 300-byte app write, delays reading until three
bytes have crossed and only two credits have returned, then drains the
request one byte at a time. This checks progress after a full receiving
queue and ordered data past the 256-byte ring boundary. The same two
runners carry the half-close, reply and final EOF. The fixture checks
the total bytes delivered in each direction and both connection releases.

These are application-level flow and lifecycle checks on synthetic peers.
The credit notifications and wakeups replace real transport scheduling.
This step changes the fixture and tests only. It makes no claim about
real QUIC congestion control, handshake, relay or device behavior.

Linux Blood 0.0.25 (store #e480e909), one compiler job, passed 19/19
native debug and 19/19 release. Two additional focused runs with
`blood test iroh_stream -k 'loopback sends'` each passed 1/1.

## Pending dial preparation

`Runner.run_pending` adds a nonblocking `DialPreparation` service. The
existing `Runner.run` and `Transport` API stay available through an
immediate adapter. Pending attempts and attached peers share the per-node
stream limit. The worker keeps the already bounded peer address and polls
each retained ticket at most once per turn. Waiting alone does not keep
the worker busy. The provider starts work on the first poll, calls
`Pump.wake_owner` when a result is available and returns either a ready
peer or a refusal on a later poll.

A waiting attempt receives one cancellation callback when the app
retires the ticket or the worker exits. Returning a terminal result ends
the provider's responsibility for that attempt. The runner rechecks the
ticket before publishing a ready peer and disposes of late connections.
The app still owns its dial deadline. Transport-specific timeouts and
connection setup remain the provider's responsibility.

The app test signals readiness during the check before parking. It
cancels one waiting attempt, cancels another during its ready callback,
then succeeds and reads on the same single slot. A separate zero-idle
test checks that an unavailable provider reaches parking after the first
command and one idle turn, then receives exactly one cleanup callback.
No endpoint, credentials or wire data are involved.

Linux Blood 0.0.25 (store #e480e909), one job, passed the offline
real bquic source graph check and the 14 selected app signatures.
Key and start remain excluded. Native debug and release each reported
the following.

    ok listed=0 picked=21 executed=21 passed=21 failed=0 skipped=0 refused=0

## Provider deadlines and shutdown

`Runner.run_timed` accepts a `ProviderTimer` layer together with
`DialPreparation` and `Transport`. The existing runner entry points
supply a layer with no deadlines. The provider reports its earliest
absolute monotonic timestamp in `std.sys.Clock.now()` nanoseconds. It
must wake the pump when another task installs an earlier deadline, and
consume all work due through the supplied time on `expire`. Callbacks
must remain nonblocking. The runner suppresses repeated, already
serviced timestamps until the provider disarms or advances the timer.

The worker arms its signal before sampling deadlines. It checks for due
work on busy turns too, then prunes cancelled attempts before polling.
It samples again after the transport callbacks and parks until the
earlier of the provider deadline and remaining node idle allowance.
Idle shutdown wins a tie. A timer wake alone does not extend idle life.
If a positive timed wait ends without a wake or any clock progress, the
runner tears down once instead of repeatedly polling a frozen clock.

Synthetic checks cover overdue and saturated timestamps, idle cutoff
arithmetic, a pending dial that expires while the node stays live, a
stale alarm offered after expiry, shutdown before a future deadline,
and stopped clock cleanup. The expiry test leaves the timestamp armed
and bounds callback counts to detect spinning. The provider rejects the
expired dial. No connection is fabricated on expiry. These checks exercise
the scheduler without connecting it to live QUIC recovery or endpoints.

Linux Blood 0.0.25 (store #e480e909), one job, passed the offline
bquic source graph check and the 14 selected app signatures. Key and
start remain excluded. Native debug and release each reported this result.

    ok listed=0 picked=25 executed=25 passed=25 failed=0 skipped=0 refused=0

## Earlier deadline from a second task

One offline app opens a QR connection while a Sync dial waits on the
same two-slot node. Once the worker has sampled its long deadline after
the pending poll, another task publishes an earlier deadline and calls
`Pump.wake_owner` outside the shared lease. On expiry the synthetic
provider updates `Pump.path` for the active ticket. The test repeats
this sequence and checks `app_is_direct` from the app side for a change
from false to true and back to false. The worker must respond within
two seconds per update, before its ten-second idle cutoff.

The provider records the deadline sample before the worker's wait.
This covers the armed-to-park interval as well as a worker already
asleep. The app closes while the other dial still waits. The test joins
both tasks, verifies one admitted peer, one disposal and one preparation
cancellation, and rejects a path update on the retired ticket. All path
changes come from synthetic callbacks. Actual network path detection
and connection establishment remain unwired.

Linux Blood 0.0.25 (store #e480e909) passed 26/26 native tests in both
debug and release. Three focused debug repetitions each passed 1/1.
In a separate disposable workspace, removing only the second task's
wake caused the path-update wait assertion to fail (0/1, no refusals).
The contract check matched 14/16 signatures with key and start excluded.
The production runner and source graph are unchanged from 380e6971.

## Drain before replacing a worker

Closing the app retires its node immediately. If a worker was claimed,
the hub retains a slot until that runner has cancelled pending attempts
and disposed all peers. New launches cannot exceed the node bound, and
hub close refuses while a runner is still draining. The runner can also
finish before the app calls the stop callback. In that order the callback
releases the slot. Callers must still run every claimed runner and join
the task before disposing any resources it borrows.

A one-node fixture closed the app between claim and first turn. Before
the change the focused test failed (0/1). It now checks that a replacement
and premature hub close fail, and that a replacement succeeds after the
runner drains. The busy cancellation test also verifies the hub stays
open during disposal. Native Linux Blood 0.0.25 debug and release each
passed 27/27 with synthetic peers.

## Reporting paths without app tickets

A transport knows which path it uses for a connection. For an incoming
peer it does not receive the ticket allocated during acceptance. The
optional PathSource layer lets Runner.run_routed sample the connection
before publishing a route and after each transport poll. Changed values
update the corresponding pump lanes. An external change must wake the
runner. Providers report false on relay or path loss. None is reserved
for externally managed paths. Existing run, run_pending and run_timed
callers retain control of their own path updates.

A synthetic transport accepts a direct peer while dialing a second peer
over a relay. Two app network changes reverse both paths independently.
The incoming app_is_direct assertion failed against the previous runner.
Both native modes on Linux Blood 0.0.25 passed all 28 cases with the new
adapter. The source of real endpoint path information is still external.

## Prepared connection handoff

Before starting a claimed runner, call incoming_queue to obtain a
ReadySource for each producer. All producers share a single bounded FIFO.
Installing it replaces Transport.incoming. The queue holds up to the
configured number of streams in addition to the active and preparing
peers. Callers can pause acceptance on Full and retain the returned peer
for retry. Closed returns the peer for disposal. Queued transfers
ownership to the worker and signals it even if the worker is already
parking. Release every ReadySource when its producer exits.

The runner takes at most one offer per turn when capacity is available.
It drains outstanding peers through Transport.dispose before returning
its node slot. There is no lease around a user callback. A shutdown
racing a producer either returns the peer or accepts it for disposal.

The one-slot tests use two producers, overflow, an app shutdown before
the first turn, a late submission, and two different kinds of accepted
stream. One test publishes only after the worker observes its empty queue.
Removing the wake in a disposable copy caused the first accept to fail.
The first scratch implementation tried to overwrite a linear optional
channel and the compiler refused it. The runner now owns a linear vector
of zero or one channel and consumes it explicitly on shutdown.

Linux Blood 0.0.25 passed the real bquic source graph and all 30 native
debug cases with the queue enabled in the two new fixtures.

## Scheduling bquic connection deadlines

The worker now reads Connection.deadline after transport flush and waits
for the earliest connection alarm, provider alarm or idle cutoff. After
each nonblocking poll it runs Connection.expire if due, processes the
resulting events and calls flush. A retained timestamp does not spin
the runner. The owner still supplies receive, transmit and disposal.

The offline fixture checks both method signatures against connection.blood.
It arms an early connection alarm from flush while leaving the provider
alarm beyond the idle cutoff. The old runner slept through the connection
alarm and failed the focused test. With scheduling enabled, Linux Blood
0.0.25 passed the real bquic source check and all 31 debug tests. No
packet, handshake or cryptographic code changed.

## Rolling back a claimed worker

Call Runner.abandon when startup fails after a claim and before the
worker runs. It shuts down pending requests and disposes accepted offers
before returning the slot. It never polls transport or publishes a peer.
Running with a zero idle budget admitted both queued peers in the
regression because a busy turn does not count toward idle shutdown.

On Linux Blood 0.0.25 the earlier queue and connection timer suites also
passed in release at 30/30 and 31/31. With explicit rollback the source
check against real bquic and all 32 synthetic debug tests passed.

## Keeping incoming peers queued while dials occupy the node

A dial takes a node slot before the worker reads its command. Counting
only active peers and polled preparations missed the other queued dials.
With three outstanding dials the old worker consumed a waiting inbound
peer too early and admitted just one of two usable peers.

The worker now checks Node.has_slot against both node and worker limits
before taking an offer. The admission path still checks capacity because
a dial can race that snapshot. The regression keeps one dial pending,
completes another, then uses a refusal to make room for the inbound peer.
It verifies cancellation of the pending attempt and disposal of both
established peers on shutdown.

Patched Linux Blood 0.0.25 passed all 43 standalone node tests and 33
stream tests in debug and release, plus the real bquic source check.
The prior rollback suite also passed 32/32 in
release. These are offline cases with synthetic connections.

## Preparation callbacks and cancellation

A pending ticket is now checked immediately before polling it. This
reuses the ordinary stale-ticket check instead of checking all tickets
before starting the first callback. One callback can cancel the next
ticket and queue a retry without starting work on the cancelled ticket.

The first retry fixture omitted the source queue and tripped the test
transport's incoming guard. With the queue installed the previous
worker failed the expected start and cancellation counts. The updated
worker starts only the first attempt and its replacement.

The real source check passed on Linux Blood 0.0.25. All 34 existing
runner and stream tests passed in debug. A separate endpoint fixture
in the same scratch run was refused because it constructed a linear
struct outside its package. It is excluded from that count.

## Server endpoint streams

Use one EndpointRoutes per bquic Endpoint and ConnId pair. The server
keeps ownership of the connection. It reads Endpoint.event, selects a
kind for each opened stream and calls incoming on the corresponding
table. Feed subsequent events to that table with the original ConnId.
An unrelated event is returned to the owner. Use has to dispatch queued
output, input to advance readable streams and sweep to recover cancelled
stream IDs. Release the table on shutdown even if the server has already
discarded its connection.

The adapter uses Endpoint.with for stream operations only. Endpoint
receive, transmit, sent, expiry and event polling all stay with the
server. Losing a ConnId retires its app tickets. The adapter does not
create a server or select a transport.

The fixture compares its Endpoint.with signature against the real source.
An app handle accepts a synthetic Sync stream, sees a direct path change,
reads through a full queue, resumes a blocked response, finishes the
write side and observes teardown when the connection is replaced. An
unrelated close cannot retire the active stream.

The fixture now creates its linear endpoint in the defining package.
The real source check first refused two overlapping borrows. Copying
the connection ID before borrowing the route table resolved both.
Patched Linux Blood 0.0.25 passed the real bquic source graph and all
35 offline debug tests. No server, packet or handshake was created.

## App handles through an endpoint-owned server

The two-sided fixture now runs in two configurations. One uses the
standalone worker at both ends. The other leaves the client alone and
routes its request to a server that owns its connection. The server
handles Endpoint.event results and registers only an Opened event for
the matching ConnId. An event for another peer with the same stream
number cannot publish an app ticket.

The test uses app_dial and app_accept, checks the server path, stalls
the reader until the two-byte inbox and one-byte transport window are
full, then verifies 300 request bytes in order. The client finishes its
write side and still reads a two-byte response and EOF. Both app owners
shut down, both workers join and the hub closes. These are in-memory
bytes passed through the existing send-buffer and reassembly sources.
The fixture drives synthetic credit and delivery. No QUIC endpoint,
live transport, handshake or app backend was activated.

The extracted test helper first tried to provide Host outside a test
root. The tests now provide Host and PoolTasks and the helper declares
its required services. The server's one-quantum turns also exposed a
fixture assumption that the peer must receive the last byte before a
separate finish. A finish needs no byte credit. The fixture still
requires an empty one-byte window for payload data, rejects a second
pending finish and checks final-byte delivery in a separate regression.

Patched Linux Blood 0.0.25 passed the earlier endpoint suite in release
at 35/35. With the two-sided server and finish regressions, the real
bquic source check and all 37 offline native tests passed in debug and
release.

## Sharing one app pump across server connections

EndpointRoutes.dispatch selects output by app ticket. An unrelated
table returns None before borrowing its connection so the owner can
pass the same work to the next table. A matching table returns a Step,
including Stale if its connection disappeared.

The fixture uses two server-owned connections with the same stream
number and three app handles. One reader stalls through four path
changes. Ending its sibling removes just that stream from the sweep.
The other connection still reads a request, sends a response and
finishes. Closing it does not lose the first reader's queued byte,
readable edge or EOF.

Patched Linux Blood 0.0.25 passed all 38 native stream cases in both
debug and release and the real bquic source check.

## UDP provider boundary

The separate iroh_datagram package owns a nonblocking UDP port and
reusable input and output batches for an existing bquic Connection
or Endpoint. Use a dedicated port for each owner. Port.borrow lets a
poller monitor readiness while the app scheduler remains responsible
for wakeups, owner events, deadlines and expiry. Deregister before close.

A receive turn takes at most 64 datagrams. A flush transfers at most
the requested budget or 64 datagrams. Transfer.count always names the
successful prefix. More asks for another turn, WouldBlock asks for
readiness and Idle means there was no work or the budget was zero.
Stop the port on Failed or ShortWrite. Before retrying a pending batch
the driver calls sent with zero so bquic can discard stale datagrams.
The port never constructs an identity, handshake or protocol message.

Run bash checks/net/iroh/datagram/run.sh for IPv4 loopback checks.
The fixture copies the vendored Batch and compares six method
signatures against the actual bquic owners. Synthetic owners exercise
real nonblocking sockets between ephemeral loopback ports, including
source addresses, batch boundaries, a delayed suffix and poll wakeup.
The separate check-source.sh accepts the path to the pinned compiler
checkout and checks the real bquic graph without running a server.

On Linux Blood 0.0.25, both cases passed in debug and release. The
debug trace confirmed four loopback binds, four sends and four
successful receives. Removing the zero-count retry from a disposable
copy failed the stale suffix regression. This is a socket and batch
check with synthetic owners, separate from the app handle tests.
The real bquic source graph also passed with the poller integration.

## App handles over localhost UDP

Use bash checks/net/iroh/stream/run.sh --loopback to include an
integration test with an ephemeral IPv4 loopback port at each end.
Only the staged test manifest grants Net and imports iroh_datagram.
Without this flag the stream suite continues to run in memory.

A queued app dial publishes its route. A client write and finish pass
through the stream pump and UDP port to a server-owned stream. The
server accepts the app handle, reads the request and EOF, sends a reply
and finishes. The client reads the reply and EOF. Both sides remove
their tickets, sweep their routes and close.

The fixture requires a complete synthetic write and finish per
datagram. It checks both source addresses and uses the unchanged bquic
batch implementation, but does not implement QUIC or the iroh protocol.
The app registry, pump, route handling, UDP sockets and poller are
real. No address is resolved and no relay is contacted.

Patched Linux Blood 0.0.25 passed all 39 cases with --loopback in
debug and release. The debug trace showed two loopback binds, two
sends, two successful receives and no connect calls.

## UDP event driver

iroh_datagram.Driver binds one nonblocking port and a poller for one
existing client connection or server endpoint. Call client or server
with a maximum wait in nanoseconds. A turn preserves outstanding events
for the owner, flushes at most one batch before sampling deadlines,
receives at most one batch and services at most one due timer. After
an expiry, service any resulting events and turn again to flush. A
retained timestamp does not cause repeated immediate expiry. A busy
send still checks for readable or waking events without parking.

After a blocked send the driver watches for writable readiness until
the socket is writable. On the next turn the port revalidates any
unsent suffix. A wake handle lets another task signal queued work or
shutdown. The caller checks its own stop flag and routes owner events.
An idle turn does not close the socket. Faults or socket errors are
terminal. Close the driver to deregister and release its descriptors,
and release the wake handles separately.

The original check caught transfer statuses moved out of borrowed
results and a test that tried to use a file-private helper. The driver
now consumes transfer results and the fixture uses a package-local
helper to inject WouldBlock. Readiness polling uses real loopback ports.
The tests also cover queued events, timer wake, stale timer suppression,
idle poll, writable disarm, wake and post-close handle behavior.

Both sides of the app loopback test now use the same driver. Patched
Linux Blood 0.0.25 passed 4/4 UDP tests and 39/39 stream tests including
loopback in both native modes. The actual bquic graph passed. The debug
trace recorded two localhost sends and two successful receives. The
synthetic QUIC boundary and held app activation remain unchanged.

## App wakeups on the UDP poller

Call Pump.watch with the driver's waker before checking for app work.
The pump retains one share and refuses duplicate registration. The
caller releases its original handle. Before replacing the poller use
Pump.unwatch. Pump.stop wakes and releases its registration automatically.

The pump shares the wake handle under its queue lease and restores the
queue before waking or releasing it. The existing wait flag still wakes
app waiters. Client writes, finish, room freed by a reader, queued
dials, cancellation and shutdown reach the socket poller. The owner's
own input, EOF and completion notifications do not echo back to it.

The two-sided fixture now waits for the app dial on the same poller
used by UDP. A separate case checks that registering and detaching
preserves the original queue wakeups and that stopping the pump wakes
the driver even without an incoming datagram.

The first fixture propagated a readiness error before joining the
child dial. Blood rejected that path because the task handle was
still live. The fixture now records the poll outcome and joins the
child before checking the result.

Patched Linux Blood 0.0.25 passed 43/43 standalone node and 40/40
stream cases including loopback in debug and release. The real bquic
graph passed. The debug trace contained three loopback binds, two
sends, two successful receives and no connect calls.

## Server endpoint and app worker

The optional iroh_server package binds a nonblocking UDP driver to
the app pump. Server.bind and the standalone Runner share one exclusive
Hub claim. Duplicate claims close their new socket and poller. The app
can still request shutdown while that slot drains. Server.close releases
streams, socket and slot. The caller retains its existing bquic Endpoint.

Use the same Endpoint on every Server.step. The worker exposes dials
and refresh commands to the owner and gives socket I/O a turn between
control requests. The owner decides admission on Opened and supplies
the negotiated kind and path. The server borrows each connection only
for its routed stream operations. Server.path propagates path changes.
On retirement, Server.sweep returns connection and stream pairs for
owner disposal. Unrouted client work is returned with the I/O outcome
and still needs the owner's dispatch or cancellation. Treat a failed
turn, socket error or transport fault as terminal.

Run checks/net/iroh/stream/run.sh --server with or without --release.
The first attempt omitted the server member from the temporary fixture
workspace. The script now includes it only for this opt-in test. The
server tests use real pollers and local UDP ports. Synthetic connections
exchange test bytes, with write and finish on separate turns. The actual
bquic graph has a separate check in checks/net/iroh/server/check-source.sh.
No key, handshake, relay, external peer or application startup is tested.

Patched Linux Blood 0.0.25 passed 2/2 server cases in native debug and
release. The debug trace captured four ephemeral loopback binds, two
sends, two successful receives and no connect calls. Cases cover the
app request and reply, duplicate worker rollback, direct path changes,
retirement, app shutdown and unclaimed writes during network refresh.
The separate real Endpoint graph passed and debug loopback passed
40/40 stream regressions. The node gate still covers 14/16 signatures,
excluding the held key and startup entry points.

## Outgoing streams on an established server connection

Server.associate attaches a pending app dial to an existing server
connection after its owner selects the peer, kind and locally opened
bidirectional stream. The owner remains responsible for disposing of
refused streams and for retrying or cancelling pending dials. Reusing a
peer updates path reporting before publishing the app ticket. Retiring
that stream leaves other streams on the connection available.

Patched Linux Blood 0.0.25 passed all three synthetic server cases in
debug and release and checked the real bquic graph. The reuse test
covers a stale connection, wrong initiator, unidirectional stream,
duplicate completion, output dispatch and independent retirement.
The preceding UDP server change also passed all 40 stream regressions
in release.

## Dedicated client and dual app exchange

Client.bind claims a separate app node and UDP socket for one existing
client connection. Server and Client use the same exclusive claim and
rollback code. Client.step passes negotiation events and control work
to its owner, handles stream input and output, and delegates readiness
and expiry to the existing datagram driver. Supply the same connection
each time. Client.associate publishes the app ticket only after the
owner matches the peer and kind to a locally opened stream. Client.admit
accepts an owner-selected peer stream. Close the worker on a terminal
event or I/O failure, then dispose of the connection separately.

The fourth --server case starts an app dial in a child task and drives
both ends by worker turns. It checks path changes, app accept, payload
and EOF in each direction, independent stream cleanup and shutdown.
Both app handles use the real Blood queues. The two synthetic owners
move only test bytes across localhost. Each side uses its own port and
node. No handshake or peer discovery is performed.

Patched Linux Blood 0.0.25 passed 4/4 cases in debug and release. The
debug trace recorded seven ephemeral localhost binds, four sends, four
successful receives and no connect calls across the suite.
The separate graph check passed against the real bquic Connection
and Endpoint. Live app activation and identity remain held.

## Terminal faults and app waiters

Both workers now retire the app node before returning a terminal socket
failure, poll error or failed transfer. A dedicated client also retires
the node on the connection's Closed event. A single server peer closing
still retires only that peer. The owner may call abort for a terminal
error outside the driver. Repeated aborts are safe. The worker retains
its slot until close so a replacement cannot race a draining socket.

On patched Linux Blood 0.0.25 all six --server cases passed in debug
and release. One case filled the one-byte app queue while the transport
had no send credit. Linux rejected the synthetic 65,536-byte datagram
to the worker's own ephemeral port with EMSGSIZE. The app write failed,
the node retired before close, and the next turn stopped. Another case
closed a client with an accepted handle and a pending dial. Further
accept, read, write and path queries observed the closed node.

The debug trace recorded nine localhost binds, four successful sends,
four successful receives, the expected single failed send and no
connect calls. The real bquic source graph passed separately. These
tests leave live negotiation, identity and app activation untouched.

## Framed app streams

Use iroh_stream.send_frame and iroh_stream.receive_frame with an existing
app registry and stream handle. Pass opaque frame bytes, with one reader
per stream and app tasks separate from the transport owner. The sender
reserves a whole frame through one app write so a concurrent writer cannot
interleave the four-byte big-endian header and body. Large frames can
cross many pump turns. The receiver waits for exactly the advertised
body and rejects lengths above Road's 1 MiB cap before allocating.

An empty frame differs from EOF. EOF on a boundary leaves the write
half available for a reply. A truncated header or body, overlong input,
failed read or failed write ends that stream. An oversized local frame
is rejected before writing. Temporary send buffers and incomplete
receive buffers are cleared before returning. Callers own returned bytes.

The dual worker case sends a data frame and an empty frame together,
then replies after EOF. The opt-in --server harness stages the existing
Road buffer, limit and frame parser in its temporary workspace so the
same received bytes must parse through both implementations. No Road
backend is started. A one-byte queue forces repeated short reads and
fragmented output. Additional cases exercise incomplete headers, missing
body bytes, raw-frame flags, oversized lengths and capacity recovery.

Patched Linux Blood 0.0.25 passed 8/8 worker cases in debug and release
and checked the real bquic graph. The trace showed the paired 11-byte
request and 6-byte reply on localhost. The underlying QUIC owners remain
synthetic, with no negotiation or default app activation.

## Bounded app frame port

FramePort.open takes an already accepted or dialled app stream and a
positive frame capacity for each direction. Keep the port on the app
thread, with one owner per stream. Give its reader and writer to
separate tasks under the same node worker. Their run methods consume
the task ends. Neither should run on the socket or app event loop.

FramePort.send copies one frame into the outbound queue or reports
Full, Closed or TooLarge. Keep the caller's frame until Queued.
FramePort.next polls the incoming queue without waiting. An empty
poll differs from a zero-length frame and the final read status.
The reader waits when its queue is full. The writer waits for pump
credit. Neither blocks the caller of send or next.

FramePort.finish closes admission and lets the writer drain before
sending FIN. A clean incoming EOF still permits a reply. To cancel,
call abort before joining the tasks. On a launch failure also release
each unstarted task end. Once joined, close the port to end the app
handle and clear unclaimed queue buffers.

Patched Linux Blood 0.0.25 passed all ten worker cases in native debug
and release. The separate real bquic graph passed. The new cases run
the task ends with controlled queue contents to check capacity, order,
FIN, reply delivery and abort with outstanding frames.

## Native app frame task owner

FrameSession.open wraps an established app stream with a bounded
FramePort. It verifies that the stream is registered on the supplied
Hub. Only the optional iroh_server package now declares Scheduler for
its two native Blood threads. No session starts automatically. The
caller continues to drive the socket separately.

Open returns None on an invalid handle, wrong Hub or failed launch.
After a successful port claim, launch failure releases each unstarted
task end, aborts the port and joins any started worker. send and next
never wait for stream credit. finish drains the queue before requesting
a stream FIN. done reports app thread completion, not confirmation that
the peer received the bytes. Drain incoming frames and finish transport
work before closing a graceful session. To cancel, abort first. close
interrupts pending work and joins both threads before releasing the port.

The first test build rejected non-shareable service setup inside a
parallel closure and a missing Threads provider. Each thread now
constructs its app worker in its own entry function. Tests explicitly
provide Threads.Live or Threads.Denied. Patched Linux Blood 0.0.25
passed all twelve worker cases in native debug and release. The new
cases cover actual worker threads on a one-byte pump, a blocked writer
and waiting reader on cancellation, and rollback when thread creation
is denied.
The combined source graph passed with the vendored bquic owners.

## Established app session adapter

Established.open wraps one already admitted stream before either side
has sent its first app frame. The app owns this value and serializes
calls. send and next require the correct session ID, host flag and
next frame number. A refused send or empty poll leaves its counter
unchanged. over checks for a final status without consuming buffered
frames. way reads the current direct or relay flag on a live binding.
Explicit abort ends polling immediately. Close joins the app workers
and clears any retained frame and session identifier.

The opt-in --server check now compares the four method signatures
against the current app Link declaration. A paired test supplies two
established app handles and transfers their synthetic data over small
pump batches. It exercises wrong IDs and sides, duplicate and skipped
numbers, live path updates, a reply and EOF after outstanding frames.
It does not implement discovery, negotiation, transport selection or
the other Link methods. No app or Road provider changes are applied.

Patched Linux Blood 0.0.25 passed 13/13 worker cases in both native
modes and checked the combined source graph against vendored bquic.

## Two established sessions over UDP loopback

The --server harness now drives the same local app dial fixture twice.
One case checks the Road framing directly. The second opens the
Established adapter on both app handles with native reader and writer
threads on each side. The client and server socket workers progress
in two-byte stream turns. The test changes path state, sends a frame
and an empty frame, waits for EOF, replies on the other half, drains
both route tables and shuts down the app.

Both UDP sockets, frame queues, stream handles and pollers are real
Blood implementations. The QUIC connection and endpoint owners remain
synthetic and transfer test bytes directly. The debug trace includes
the 11-byte request and six-byte reply. Across the suite it recorded
eleven ephemeral localhost binds, six successful sends and receives,
the expected failed oversized send and no connect calls.

Patched Linux Blood 0.0.25 passed all fourteen worker cases in native
debug and release. The preceding real bquic source check still covers
these production files, which are unchanged by this test.

## Exclusive framed streams

FramePort.open now claims one reader and writer pair under the node
lease. Each ticket generation can succeed once. This prevents two
established sessions from splitting a single stream between readers.
Zero capacity leaves the stream available. A failed thread launch
after claiming closes the affected stream so a later session cannot
inherit a partial frame.

The new stream/run.sh --workers mode runs the node, stream and server
tests together. It covers racing claims, duplicate opens, a denied
thread launch, cancellation, normal close and reuse of a one-slot node.
Only the temporary test workspace grants the stream tests localhost
socket access. The paired workers still use synthetic QUIC owners.

Patched Linux Blood 0.0.25 passed all 98 combined cases in both
native modes. The source graph check passed against vendored bquic.

## Established automatic sync sessions

The optional SyncSessions table holds a bounded set of automatic sync
streams in one app registry. App handles increase monotonically within
that registry. Each session gets a local name, and met returns it once.
The table preserves entries until they have been announced. It routes
frame calls by local name, side and sequence and rejects stale calls.

The app records a retry hint with done. When keep omits a previously
announced session, the table stops admitting sends and requests FIN
after queued frames. The transport owner takes the departing session
and its hint, drives the drain, then closes it. Shutting down a table
cancels and joins any sessions it still owns. The table does not
schedule dials, discover devices or activate an app provider.

The server harness checks seven connected Link methods. Both ends of
the paired UDP loopback test use tables with native Blood threads and
synthetic QUIC owners. Tests also cover full tables, denial of task
startup, wrong stream kind, stale IDs and reuse. Patched Linux Blood
0.0.25 passed all 16 server tests in native debug and release and the
combined source check against vendored bquic.

## Scheduling sync reconnects

SyncRetries takes an owner-supplied set of up to 32 numbered devices
and local handles. It uses monotonic milliseconds and keeps no addresses.
The owner polls for work, resolves the target and cancels superseded
dials. The scheduler accepts a completion only for the corresponding
app registry, target and attempt generation. A departing session releases
its own connection generation. Old completions cannot displace a newer
attempt.

The timing matches the two policies in Road auto. Device dials run at
one-minute intervals with a one-second head start for local discovery,
a five-second hurry throttle and a ten-second attempt timeout. Nearby
hosts use a six-second connection timeout and five-second retry. After
a local session, done(None) waits for reappearance, an explicit delay
is capped at one day and no report means five seconds after silence
or thirty after receiving a frame. The table reports trying and no
answer via the eighth checked Link method, tried.

The UDP test now repeats its native worker exchange in the same app
registries with fresh sockets and stream handles at the simulated
minute boundary. Both peers use synthetic QUIC owners. The --server
harness passed all 18 cases in native debug and release on patched
Linux Blood 0.0.25. The source graph passed against vendored bquic.
Discovery, address resolution and app provider activation stay external.

## First frame and session admission deadlines

The owner calls SyncSessions.expire with monotonic milliseconds.
The bound is one scan of the session table. A session unclaimed
by met after ten seconds aborts and goes directly to depart. A silent
guest waits ten seconds for the host offer. The host waits fifteen
seconds for an answer. These are Road's UNMET, OFFER and ANSWER
limits. Announced sessions remain visible to over and done before
keep removes them. A frame or clean remote FIN preserves the open
write half. Old timestamps cannot expire a replacement connection.
A nearby target that vanishes and returns or changes round stays
busy until its prior session retires. The prior retry hint cannot
park the new appearance.

The --server harness passed 21 cases in both Linux native modes
on patched Blood 0.0.25. The real bquic source graph check passed.
All times in the new boundary tests are simulated. No new timer
thread, wall clock dependency, discovery or live activation was added.

## Unchanged vendored endpoint test

Run bash checks/net/iroh/endpoint/offline.sh with the local compiler
checkout path, adding --release for the second mode. This isolates
the vendored bquic, TLS and mlkem packages and resolves the verify
test dependency from the pinned Blood checkout at f81cf33e. The only
vendored file changed in the temporary workspace is the manifest.

The original test named “our client and our server agree” establishes
an in-memory endpoint and client using its bundled example.test setup.
It checks three client streams, two server streams, the client metadata
and the negotiated echo protocol.

Both patched Linux Blood 0.0.25 modes executed exactly one case with
no failures or refusals. The socket traces showed no IPv4 or IPv6
calls. This is engine coverage. It does not exercise the app adapter
or a separate iroh implementation.

## App frames over the in-memory engine

Add --app to the endpoint offline command to run the app bridge.
The test uses the original private TestNet factory. Temporary copies
of the stream, session and established adapter sources use the test
package namespace so the test can reach that factory without creating
a circular dependency. Only the disposable package gains the node
dependency and worker capabilities. Vendor fixture values and source
files are unchanged.

After the fixture connects, the test opens a real bidirectional QUIC
stream and associates it with an app dial. Two native Established
sessions send a three-byte request and a two-byte reply, each with
FIN. The actual Routes and EndpointRoutes tables service the stream
in two-byte turns. The fixture delivers datagrams in memory. Its echo
application is not used to produce the reply.

Patched Linux Blood 0.0.25 passed this one case in native debug and
release with no failures or refusals. Staged adapter sources matched
after reversing the namespace prefix. Both socket traces recorded
zero IPv4 or IPv6 calls. Discovery, production endpoint setup and
interoperability with a separate iroh implementation remain untested.

## Physical localhost hop for real QUIC app packets

Use --loopback instead of --app to send the app exchange over a pair
of ephemeral localhost UDP sockets. The test starts with the same
in-memory TestNet setup. Once connected, it sends each due datagram
to the opposite socket. It verifies the sender, length and payload
before replacing the scheduled bytes with the bytes actually received.
Both directions must carry traffic. The fixture retains its own
logical addresses and clock.

Patched Linux Blood 0.0.25 passed one focused case in native debug
and release. Both traces showed two localhost UDP binds, a 36-byte
datagram and a 40-byte datagram sent and received in opposite
directions, and no IP connect calls. The original endpoint, stream
routes and native app workers handle the request, FIN and reply.

This exercises localhost transport of the app packets after fixture
setup. It does not use the production socket driver, discover peers,
choose a relay or test a separate iroh implementation.

## Relay packet forwarding fixture

Run bash checks/net/iroh/endpoint/packet-vectors.sh with or without
--release. The temporary package includes the existing frames and held
queue sources. Its forwarding fixture uses the client packet header
encoder, checks the intended destination, models one relay hop and
hands the incoming packet message to the existing parser. Opaque
synthetic tags stand in for already attached peers.

Four tests passed in each native mode with patched Linux Blood
0.0.25. They cover both tags, ECN, packet limits, segmented payloads
with a short final packet, malformed envelopes, the first 64 queued
packets and their three-second expiry. These are data-message tests.
No login, WebSocket upgrade, network socket or live relay is involved.

## Established app streams over simulated relay messages

Use --relay in place of --app in checks/net/iroh/endpoint/offline.sh.
After the original in-memory TestNet connection setup, the client
and server exchange a three-byte request and a two-byte reply with
FIN through the real QUIC and app stream implementations. Each due
datagram passes through the original outgoing relay packet encoder,
the test-only forwarding fixture and the incoming packet parser.
The test verifies unchanged bytes, traffic in both directions and
a relay route reported by each app session for the supplied path.

Patched Linux Blood 0.0.25 passed this case in native debug and
release. Both traces showed zero IPv4 or IPv6 socket calls. Route
selection, the forwarding hop and endpoint tags are synthetic.
No relay login, WebSocket, discovery, live provider or independent
iroh implementation was exercised.

## WebSocket boundaries around relay packets

The packet-vectors.sh suite also exercises the original WebSocket
frame writer and reader with synthetic binary messages. Two cases
cover 35, 125, 126, 65,535 and 65,536 bytes including the relay
header. One checks the masked client bytes against a fixed test mask.
The other feeds partial headers, a truncated payload, then a complete
forwarded packet followed by a separate ping. The parser must leave
the next frame intact and reject masks from a server.

All six packet cases passed in native debug and release on patched
Linux Blood 0.0.25. The relay sources were unchanged and neither
trace recorded any IP socket calls. The test does not create a
client, perform the upgrade or log in.

## Associated QR session owner in the offline harness

Use checks/net/iroh/stream/run.sh --server -k 'associated QR'
with or without --release. The harness checks five method signatures
against app.link.Link. Its bounded QR table associates each synthetic
session name and application role with a previously admitted QR stream.
It rejects sync inputs and duplicate handles or names and drains an
omitted session through FIN while continuing to serve the others.

Patched Linux Blood 0.0.25 passed two cases in each native mode,
including a paired frame transfer with real worker threads, path
reporting, sequence checks, table turnover and denied launch rollback.
Both traces had zero IP socket calls. The fixture is confined to
the checks directory. It performs no scanning, association protocol,
host discovery, provider selection or live app startup.

## Open app message consumed through both session kinds

Run bash checks/net/iroh/stream/run.sh --consumer with or without
--release. The harness stages unchanged declarations from the current
app's link.blood and call.blood, including Link, Channel.send_open,
Channel.turned, message construction, read and error types. It gives
the app's JSON parser copy its expected key_shares.sjson namespace.
No secure-session calls or substitutes are included.

A test-only outbound layer sends a synthetic open error over each
of two associated streams. It reads path state from the pump. The
app observes direct and relay path changes and handles a rejected
send. Two native receiving sessions share a registry. The test
rejects a QR name collision with the local automatic name, consumes
the streams in reverse order and checks both decoded reasons using
the original app parser.

Patched Linux Blood 0.0.25 passed one case in native debug and
release. Both traces recorded no IP socket calls. The test uses
the actual app declarations listed above and local stream pumps.
It does not call Channel.next, activate an application provider,
start discovery, exchange sealed messages or test external peers.

## Bidirectional open-frame consumer

The --consumer case now starts a native reader and writer on each
side of both streams. The test Link layer delegates send, next,
way and over to the established guest sessions. After each guest
finishes writing, the host returns a distinct synthetic error on
that stream and drains its queue through FIN. The guest checks that
a pending reply precedes EOF, that wrong-side or skipped reads do
not consume it, and that both replies parse once in reverse order.

The expanded case passed once in each native Linux mode on patched
Blood 0.0.25. Staged app declarations and worker sources matched
the original files. Both socket traces had zero IPv4 or IPv6 calls.
This remains a pump test with synthetic traffic. The app provider,
discovery and sealed session handling remain outside the test.

## Recovery after a truncated open frame

The second --consumer case injects a QR header promising four body
bytes and closes the peer after two. The native reader reports a
terminal stream through Link.over. Link.next returns no partial
frame, the path is cleared, and Channel.send_open fails. A simultaneous
sync session can still send and parse a synthetic open error.

The test then closes the workers and admits fresh QR and sync streams
under the same two names in the same two-slot node. The old handle
is gone and the old ticket cannot close the replacement. Both new
streams loop complete errors through the local pump and parse them
from sequence zero. The test explicitly supplies fresh streams.
Automatic reconnection and provider startup are outside this check.

Patched Linux Blood 0.0.25 passed both consumer cases in native
debug and release. No IPv4 or IPv6 socket calls occurred.

## Open app messages over established QUIC and relay packets

Run bash checks/net/iroh/endpoint/offline.sh /workspace/blood --consumer
with or without --release. This combines the existing in-memory relay
fixture with the same app declarations as stream/run.sh --consumer.
The test Link layer routes both sides to native Established workers.

After the original bquic TestNet connects, each side builds a distinct
synthetic open error with Channel.send_open. Both messages and FIN
travel through the app streams, real QUIC client and server, and the
simulated relay forwarding hop. Each side reads the other message
through Link.next, parses the reason with app.link.read and observes
the terminal state through Link.over. Both check the supplied relay
route and the guest checks Channel.turned.

The focused case passed once per native mode on patched Linux Blood
0.0.25. Both traces recorded zero IP socket calls. The app declarations,
worker copies and vendored sources matched their originals after
accounting for the temporary package namespaces. This exercise uses
a local test factory and a simulated relay. It does not run discovery,
production authentication, sealed app messaging or a live provider.

## Open app messages over localhost UDP

Use --consumer-loopback instead of --consumer in the endpoint
harness. The existing application workers send different synthetic
open errors and FIN in both directions. After the original fixture
connection setup, each QUIC datagram crosses a pair of ephemeral
localhost UDP sockets. Each side reports the supplied direct route
and the guest checks the change from a previous relay route.

Patched Linux Blood 0.0.25 passed this case in both native modes.
Each trace showed two binds on 127.0.0.1, a 59-byte datagram one
way and a 64-byte datagram back, with matching receives. There
were no IP connect calls or other IP destinations. The socket
hop is real. Addressing, timing and initial connection setup still
use the TestNet fixture. This does not run the production provider.

## Two independent QUIC endpoint processes

Run bash checks/net/iroh/endpoint/offline.sh /workspace/blood --peers
with or without --release. The native test starts two copies of its
own runner, each with a single synthetic role. Each child owns its
own fixture, monotonic clock and nonblocking UDP socket bound on an
ephemeral localhost port. The private directory carries port numbers,
a launch guard and completion markers. Every QUIC datagram, including
connection setup, travels over UDP. Each receiver checks its sender.
The test maps the socket pair to the existing logical test addresses.

The unmodified guest and server turns run the original echo workload
of three 50,000-byte client streams and two 30,000-byte server streams.
Patched Linux Blood 0.0.25 passed one native case per mode. Both
traces confirmed two distinct child processes, two localhost binds,
reciprocal UDP byte counts and successful child exits. Debug recorded
221,667 and 218,099 bytes in opposite directions. Release recorded
223,806 and 217,787. There were no IP connects or other destinations.

These are independent processes running the same vendored QUIC
implementation and its example.test echo fixture. They do not use
the app protocol, production identities, live relay or discovery.
The open app message checks above remain separate.

## Open app messages between independent processes

Use --consumer-peers in the endpoint harness. Each native child owns
a localhost UDP socket and runs its own QUIC endpoint or connection
from the original test setup. After connection, each starts a local
app registry, hub, native reader and writer. The guest opens a
bidirectional stream, associates a synthetic sync dial, sends an
open error and finishes writing. The host accepts it through
EndpointRoutes, parses the reason and sends a distinct reply and FIN.
The guest reads that reply through Routes. The original app open
sender, parser and Link interface run in both processes. The private
directory carries only launch, readiness, port and completion data.

Patched Linux Blood 0.0.25 passed one case per native mode. Traces
showed separate child processes with matching send and receive
totals on localhost UDP only. Debug exchanged 2,465 and 1,436 bytes
in opposite directions. Release exchanged 2,465 and 1,435 bytes.
These totals include connection setup. Both children exited cleanly.

The harness still supplies the original fixture identity, echo
negotiation, logical addresses and direct path selection. This
does not test sealed app messages, production discovery, live
activation or a separate iroh implementation.

## Ordered delivery after packet loss and reordering

Use --consumer-recovery on the two-process endpoint harness. The
guest queues three synthetic open messages before finishing its
write half. Each is a 26-byte JSON body plus the four-byte frame
length. The test gives the stream one frame per send turn, drops
the first outgoing datagram through TestNet and sends the remaining
two in reverse order over localhost UDP. The original QUIC timers
and recovery logic take over. The host requires reasons A, B and C
in order before EOF, then replies and finishes the reverse stream.

Patched Linux Blood 0.0.25 passed this case once per native mode.
Both traces showed two child processes and only localhost UDP
traffic. Release recorded matching sends and receives. In debug
the guest sent one additional 33-byte datagram near shutdown for
which the host recorded no receive. The application messages, reply
and both FINs completed. This test does not require full socket
drain or test independent implementations.

## QR and automatic sync on separate streams

Use --consumer-dual in the endpoint harness. Two independent native
processes share one QUIC connection over localhost UDP. The fixture
associates client bidirectional stream 0 with QR and stream 4 with
sync. This is a test convention. No production kind negotiation runs
and the test adds no selection bytes to the wire.

Each peer has its own app registry with two worker pairs. The guest
sends distinct synthetic open errors and finishes both write halves.
The host accepts and answers sync before QR. The guest verifies both
replies in the opposite order, including FIN. A cross-session send
and a cross-session read are rejected.

Patched Linux Blood 0.0.25 passed this case once per native mode.
Each trace showed two child processes with matching localhost UDP
byte counts. Debug exchanged 2,498 and 1,468 bytes in opposite
directions. Release exchanged 2,498 and 1,639. The original fixture
setup and open-message limitations still apply.

## Premature QR close while sync continues

Use --consumer-short on the same two-stream fixture. The host reads
the QR request, writes a header promising four bytes, then sends two
body bytes and finishes that stream. It still parses and answers the
sync request on the same QUIC connection. The guest checks Link.over
for QR, sees no partial frame and no remaining route, and consumes
the distinct sync reply and FIN.

Patched Linux Blood 0.0.25 passed one case in both native modes.
The traces showed only localhost UDP and two successful child exits.
Debug had reciprocal byte totals. In release the guest sent 33 more
bytes than the host received before shutdown. The case checks app
stream isolation and does not require full socket drain.

## App retry and stream replacement on one endpoint pair

Use --consumer-rejoin in the endpoint harness. The guest test layer
feeds a numbered device from Link.auto into SyncRetries and maps
Link.tried into the app's unchanged Tries.note and Tries.keep methods.
The first dial failure is synthetic. The schedule rejects a poll one
millisecond before each of two minute boundaries. At each boundary
the guest dials a new stream on the same live QUIC connection.

The one-slot SyncSessions table reports each met once. The guest
rejects the old local name, sends a synthetic open error, reports done
and removes the session through keep. A test helper unpacks the linear
departure inside its defining namespace. The owner drains the frame,
FIN and peer reply before reusing the slot. Only the retry scheduler
sees simulated minutes. The QUIC clocks run at real speed.

No provider is installed. The fixture supplies the guest mapping and
an inert address in place of discovery. It exercises the app's open
frame and Inbox list methods in isolation. It does not run app.auto,
consume a secure session or establish independent wire compatibility.
The Rust fixture in checks/net/iroh pins iroh 1.7.0 and noq 1.7.0.
Stage 1 records earlier 0.0.23 results. This run uses Blood peers only.

Patched Linux Blood 0.0.25 passed one case per native mode. Both
traces showed two child processes using only localhost UDP. Debug
exchanged 1,500 and 2,529 bytes in opposite directions. Release
exchanged 1,501 and 2,529. All four send totals matched receives.

## Reconnecting the guest across independent endpoint pairs

Use --consumer-reconnect. The same two native processes keep their
app registries, with one slot each. The guest keeps its desired
device, retry scheduler and Inbox list. After the first exchange
both children dispose of their TestNet. Each creates another from
the original factory, binds another socket while its first port
remains reserved, and uses a new port file and readiness flag. No
old endpoint or stream is transferred into the next setup.

Both connections open client bidirectional stream 0. The app's
local session name must change. On the second exchange a send
under the previous name must fail. A read under that name after
receiving the new reply must deliver nothing. The guest must read
the new reason D instead of the first reply B. Both halves finish.
The two attempts use the same simulated minute cadence as rejoin.

This is an orderly replacement with a test endpoint at each end.
It does not exercise an unexpected network outage, production
identity, discovery, the iroh protocol handshake or session resumption.

Patched Linux Blood 0.0.25 passed one case per native mode. Both
traces showed two child processes, four distinct localhost UDP
ports and matching sends and receives for each connection. In debug
the guest sent 2,581 then 2,465 bytes and received 1,436 on each
connection. In release it sent 2,465 bytes twice and received
1,435 then 1,436.

## Numbered guest lifecycle

SyncGuest is an optional transport owner in the server package.
One instance spans the lifetime of its registry. The caller supplies
numbered targets and the round, handles actual dialing and cancels
attempts that are no longer current. No address, discovery or app
provider is installed. The existing SyncRetries policy determines
when to try each device. SyncSessions owns the frame workers.

One window counts attempts, live streams and departing streams. On
each turn the owner advances both sets of deadlines, including when
the window is full. A timed-out dial completion releases a still
unclaimed sync ticket. A repeated completion cannot close an admitted
reader and writer. The transport acknowledges FIN by ticket only
after accepting it for the stream. Without that notification the
owner allows the 15 seconds used by Road's LEAVE interval, then
cancels the remaining workers. This is a local drain deadline, with
no claim of network acknowledgement.

Use checks/net/iroh/stream/run.sh --server. The guest cases exercise
timeout at a full window, stale and foreign results, duplicate
admission, queued data before FIN, generation checks, a stuck FIN
and shutdown with active and retiring workers. The harness compares
eight guest methods to app.link.Link. It uses a stand-in packet
endpoint and synthetic stream handles. The separate real source
check compiles the server graph without starting a connection.

Patched Linux Blood 0.0.25 passed all 25 server cases once in debug
and once in release, including both new guest cases. The separate
real server graph passed blood check --all-errors.

## Silent peer loss followed by a fresh sync reply

Use --consumer-outage. The caller uses SyncGuest through eight
Link methods and a test-only mapping from Link.auto to one device.
The first server parses request A and destroys its workers and
endpoint with no reply and no FIN. A private file tells the guest
only that the server has disposed of its endpoint. No app message
or network packet is transferred through that file.

The guest's clock for app scheduling advances to 9,999 ms with the
stream still direct, then to 10,000 ms. The session must report over
with no inbound frame and release the only slot. A new dial is still
unavailable at 59,999 ms. At 60,000 ms the guest admits a fresh
stream after a second test setup on different localhost UDP ports.
It sends request C, rejects the old session name for send and read,
and receives reply D through Link.next on the new session. It reports
the accepted FIN to SyncGuest and verifies the slot is released.
The host checks the guest's FIN. Both rounds use stream 0.

The endpoint clocks run in real time. The simulation covers the
app deadline and retry after silence, with no device suspend,
discovery, relay selection, provider activation or secure session.

Patched Linux Blood 0.0.25 passed one case in debug and one in
release. Each trace showed two child processes, four distinct
localhost UDP ports and no external traffic. Debug had reciprocal
byte totals on both connections. Release had matching totals for
the interrupted pair. On the replacement connection the server
sent 1,501 bytes and the guest received 1,436 before shutdown.
The test checks the parsed reply and FIN in each direction of
the replacement stream. It does not require full socket drain.

## Delayed guest reads and the duplicate reply

Use --consumer-replay. It extends the outage case by withholding
guest reads on the replacement connection. Both send loops and
QUIC timers continue. The guest waits until the server's existing
recovery queue contains two sent packets with the full reply at
stream 0 offsets [0, 30) and FIN. The test records only their
wire lengths and whether each also carried an ACK. The guest then
feeds the queued datagrams to QUIC before reading a frame. It must
receive reply D and EOF once, with no next frame at sequence one.

In debug, two 65-byte packets each carried the full reply, FIN and
ACK. Both datagrams were received. The server sent 1,501 bytes
during this connection, matching the earlier release trace in
--consumer-outage. The earlier trace recorded lengths alone. These
results support retransmission of the same stream range as the
explanation for the 65 extra bytes in that run. They cannot identify
an individual packet from that earlier trace.

Patched Linux Blood 0.0.25 passed one case per native mode. Release
also showed two 65-byte packets with that same stream range, FIN
and ACK. Both traces showed four distinct localhost UDP ports,
matching send and receive totals and no external traffic. The test
parent checked two successful child statuses in each mode. Debug's
system call trace contained one child exit notification, release two.

## Guest deadlines and FIN ownership in socket turns

SyncGuest.wait_ns caps the caller's poll interval at the earliest
eligible dial, retry, attempt timeout, first frame check or departure
deadline. It accounts for the fraction of a millisecond already
elapsed without rounding up. A full window still wakes for timeouts.
A queued device without a free slot cannot force a busy loop.

Client.step_guest and Server.step_guest run the same socket turns
as step. They pass a FIN ticket to SyncGuest only for matching work
accepted by that connection on a turn without a socket fault. The
existing step API and turn types stay unchanged. The caller still
handles unrouted work, dial requests, external wakeups and terminal
errors. A local FIN does not prove the peer received the bytes.

The isolated server harness uses a synthetic packet endpoint and
localhost UDP. The additional cases exercise deadline arithmetic
and idle turns, two pending device slots, one routed and another
unrouted FIN, a successful send, and a synthetic over-limit datagram
that the local kernel rejects. No production driver is activated.

Patched Linux Blood 0.0.25 passed all 28 server cases in debug and
release, including the three new cases. The separate server graph
with the original QUIC source passed blood check --all-errors.

## Equal handles in different registries

A negative server test starts one client driver and one server
driver. The two synthetic sync sessions have the same numeric handle
and local app name in separate registries. Their underlying tickets
belong to different nodes. Both sessions start draining. The test
deliberately passes each step_guest the other registry's guest.
Both write halves finish, and neither call retires the other stream.

A mismatched call cannot notify the intended guest. The owner must
route the completion to the correct guest or wait for the existing
drain deadline. The test supplies each correct ticket explicitly
and checks that each slot retires exactly once.

The 29 server cases passed on patched Linux Blood 0.0.25 in both
native modes. The server sources are unchanged from the checked
driver revision. Only the regression test and this note changed.

## Two native socket drivers from the first packet

Run checks/net/iroh/endpoint/offline.sh with the local compiler
checkout and --consumer-drivers, adding --release for the second
mode. Each native child owns a real UDP port, poller and driver.
The previous peer harness transferred TestNet datagrams through its
own loop. Here the driver calls the original QUIC connection or
endpoint directly, including while establishing the connection.
The existing test client clock origin is aligned with Clock.now().

The bundled test factory targets 127.0.0.1 port 4433. The harness
checks that exact address before binding. The server child must bind
it and publish its port in this run's private directory before the
guest can create its connection. The guest binds another ephemeral
localhost port. Both children verify peer addresses. The Linux
preflight skipped with exit 77 when a separate loopback socket
already held the port. A bind failure also prevents client startup.
Keep this test isolated from other users of the fixture port.

The guest requests one numbered device through the test Link layer.
An app dial and driver control event associate the first client
bidirectional stream with sync. The host accepts it through Server.
Both sides use Channel.send_open, Link.next and the app's parser
for different synthetic error messages. Client.step_guest processes
the response, reports FIN to the bounded guest and releases the slot.
The host waits for its own write finish and the guest's end.

The test uses the existing server, client, datagram, stream and
session sources in the disposable bquic test namespace. It retains
the original test setup and echo negotiation. It does not discover
devices, negotiate a production stream kind, use a secure app session,
authenticate through iroh, or enable an app provider.

Patched Linux Blood 0.0.25 passed one case per native mode. Both
traces showed two successful child waits, only the two expected
localhost UDP ports and matching byte totals. Each guest sent
2,527 bytes and received 1,466. The test did not contact an
external service.

## Reusing the only slot on a live native connection

The current --consumer-drivers case extends the preceding single
exchange. The same two processes now send two different requests
and receive two different replies on streams 0 and 4 of the same
connection. Each app registry and node has one stream slot. After
each exchange the driver must consume a retirement control turn,
remove precisely that stream and find nothing on a second sweep.
The host writes a one-byte readiness marker after the first sweep.
The guest verifies its regular retry is still pending, uses the
existing urgent poll and rejects sends and reads on the old name.
After both rounds each child requires Hub.close to succeed.

An initial test called sweep without consuming the retirement
notification. It completed the first exchange but failed before
the next request, with the parent child-status assertion reporting
`1 != 0`. Waiting for the expected Refresh on both sides before
each sweep fixes the fixture. The socket driver API is unchanged.

Patched Linux Blood 0.0.25 passed the extended test once in each
native mode. Each trace recorded two successful child waits and
only the expected localhost UDP pair. The guest sent 2,648 bytes
and received 1,587 in each mode. The server recorded matching totals.
The same synthetic endpoint and open-message limits apply.

## Lost route while the guest is draining

A clean incoming EOF can finish the app reader before the worker
queues the outgoing FIN. If the endpoint loses its connection now,
the route closes the ticket and releases its pump queues. Both app
workers may already have returned. The local numeric handle can
remain in the registry, so its presence alone could keep a guest
slot occupied for the full 15-second drain interval.

The focused case in checks/net/iroh/server/server_tests.blood
failed before the change at the assertion
`iroh_node.app_stream(b, conn).is_none()` after the connection
close event. The guest now checks that the registered ticket is
still open before waiting for a transport FIN. A live stream
continues to wait for FIN or the same deadline as before.

The test uses the real server driver, registry, pump and app
workers with the existing synthetic endpoint. It withholds the
outgoing FIN and confirms no early retry while the ticket is live.
It then closes the connection, checks immediate release of the
old handle, retries on a fresh connection and delivers a synthetic
frame. A late FIN and app read for the old generation must both
be rejected. This case does not initiate external traffic or
change app activation.

Patched Linux Blood 0.0.25 passed all 30 isolated server cases in
debug and release. The original QUIC source graph passed the server
check with --all-errors.

## Retry order with a full guest window

With one free dial slot and a persistent hurry request, a timed-out
device at the front of the list could take every turn. The next
10-second timeout is longer than the 5-second hurry interval. This
made the first device eligible again before the next queued device
got a turn. Road can attempt all eligible devices in a single round.

The bounded scheduler now chooses the eligible target whose last
attempt has the lowest serial. Never-attempted slots have serial
zero and ties keep slot order. The scan covers at most 32 slots.
Existing deadlines, cadence, admission and stale-token checks apply.

The isolated SyncGuest test uses synthetic monotonic time and three
device numbers sharing one slot. It checks nine timed-out attempts,
including the regular minute boundary, verifies the remaining wait
one millisecond before each timeout, and rejects late completion of
each expired attempt. The original implementation failed the target
order assertion at server_tests.blood:1429. No dials leave the test.

Linux Blood 0.0.25 passed all 31 isolated server cases in debug
and release. The server check with the actual QUIC sources passed
with --all-errors.

## Native driver reconnect under a continuing app registry

The --consumer-drivers fixture runs two consecutive endpoint pairs
inside the same two child processes. Each child keeps one Hub and one
app registry with a single stream slot. The guest retains its SyncGuest
and changes the desired round through the existing Link.auto test layer.
Both sides close their first drivers and retire the old nodes, then bind
new sockets and use a fresh instance of the existing QUIC test factory.
Each connection must start on stream 0 and continue on stream 4.
The second pair exchanges distinct messages and must reject the stale
guest session name for reads, writes and path lookup.

Only localhost is allowed. Each round has private port and sweep markers.
The first server holds the test port until the client closes its socket.
The replacement client requires a different ephemeral port and waits for
the second server bind before connecting to the factory's localhost:4433.
An occupied port still skips the run. Both children must close their Hub
successfully. This is an orderly restart using the bundled synthetic test
setup. It does not test production identity, negotiation, resumption,
external peers or automatic recovery from unannounced packet loss.

Linux Blood 0.0.25 passed this case once in debug and once in release.
Each trace contained successful waits for the same two socket owners
through both rounds and only the expected loopback UDP sockets.
The client sent 2,648 bytes in each round. It received 1,588 then
1,587 bytes in debug, and 1,587 in both release rounds. Server totals
matched in each direction and each round.

## Matching a pending app dial to a verified client connection

Client.open_dial is an optional step for the connection owner after
it has selected the exact client connection and verified the peer
and stream kind. It compares those inputs to the driver's Dial and
requires the same node, a registered ticket and a dial still pending.
Ticket.wait_connected(0) reports Interrupted for a pending dial and
returns immediately for an open or closed ticket. The command stays
with its owner. No app provider or new wire behavior is installed.

| Result | Owner action |
| --- | --- |
| Ignored | No stream allocated. Discard stale commands or pass the command to its matching owner. |
| Blocked | Keep the pending command until stream credit returns or the attempt expires. |
| Closed | End the failed attempt and dispose of the connection. |
| Unbound | Dispose of the returned stream on its connection and clean up any pending attempt. |
| Bound | Use the established stream. The app ticket is now connected. |

The isolated fixture checks the real Connection.open signature and
controls its available credit. Tests cover another driver's ticket,
peer and kind mismatch, idle commands, a blocked dial followed by an
open, duplicate completion, slot reuse and late cancellation. A forced
stream ID collision after allocation returns Unbound and leaves the
original route and path intact. The owner releases the second ticket.
The first compile refused a moved peer label in the new test. Cloning
that label for the pending command fixed it. All 33 isolated server
cases passed debug and release on Linux Blood 0.0.25. The server check
against the original QUIC source graph passed with --all-errors.

The native fixture exercises the same helper in both connection
generations. The synthetic owner presents a wrong peer and wrong
kind first, then the expected values and finally a duplicate command.
Only a single bidirectional stream can open for each app request.
To prevent random UDP port reuse during a successful restart, the
client briefly reserves its first loopback port while the replacement
socket binds to port zero. It still requires a different second port.
The reservation closes before the port exchange.

The two-process localhost test passed once in debug and once in
release on the same Linux toolchain. Both client rounds in each
mode sent 2,648 bytes and received 1,587. Both server totals matched.
The traces showed a single reservation on a separate file descriptor,
no datagrams on that socket, and no non-loopback traffic. Matching
verified inputs here does not provide the missing peer negotiation
or authenticate an app session.

## Missing reply and scheduled retry without an app round change

The extended --consumer-drivers test makes one Link.auto call. The
original two native processes first exchange distinct open messages
on streams 0 and 4. On stream 8 the host reads a third request and
stops servicing the connection without sending a reply or FIN. It
keeps its socket bound until the guest closes the old driver. No
datagrams are addressed to an unowned port during the interruption.

The fixture uses a private file to mark that the host has read the
request. That marker controls when the test advances app time. It
is never passed to the app or its scheduler. Only app deadlines are
simulated. Native sockets, QUIC timers and driver calls use the real
monotonic clock. The guest's original direct path must be visible at
9,999 ms, then over without a reply at 10,000. The guest calls done
and keep and checks that the ticket, handle and route have retired.
A regular dial must be unavailable at 59,999 ms from the initial poll.
The test checks a remaining one millisecond wait, then takes the exact
attempt issued at 60,000 ms into the replacement native connection.

No new Link.auto or urgent request starts the reconnect. The same
app registry and SyncGuest admit the scheduled attempt, reject the
old sid, and require two distinct replies on the replacement socket.
The owner still selects the supplied synthetic peer and replaces the
drivers. This tests a silent peer and app deadlines. It does not test
a production discovery provider, authenticated session or live service.

Patched Linux Blood 0.0.25 passed once per mode. In debug the client
sent and received 2,708 and 1,654 bytes on the first connection and
2,675 and 1,588 on the second. In release those totals were 2,737
and 1,619 followed by 2,678 and 1,620. Both traces showed matching
server totals, only localhost UDP and no reservation socket traffic.

## Host admission on each native generation

The same native driver case now keeps a single-slot host SyncSessions
table across all five requests and the replacement node. The test no
longer supplies a fixed app name to Established.open on the host. The
existing GuestRequests test layer forwards the session methods to the
table for either role. Its guest-only dial methods are unused on the
host. Sync stream selection remains a supplied fixture input.

Each accepted handle must produce exactly one Link.met event with
host true and device zero. The app keeps the new name, verifies the
direct path and receives the real open frame. A previous name must
no longer expose a path, receive a frame or accept a send, even on
the replacement connection. After Link.done and removal by Link.keep,
the host checks the departure's registry, connection and retry report
before driving the exact departing stream through FIN and peer EOF.
On the silent stream it instead stops driving before any reply or FIN
can reach the guest. No identity, negotiation or app startup changes.

Both modes passed once on Linux Blood 0.0.25. Debug client traffic
was 2,734 bytes sent and 1,656 received, then 2,648 and 1,588.
Release recorded 2,707 and 1,619, then 2,707 and 1,620. Each trace
confirmed equal server totals in reverse, the same two children
across both generations, localhost only and no reservation traffic.

## App responder handoff and the guest's Inbox

Each native host stream now gets its own app responder thread in
the test. The socket owner admits the stream and lends the responder
a shared handle to the session table. The responder uses Link.met,
checks the previous name, calls Link.keep and reads the open request
through the original parser. It either queues the open reply or,
on stream 8 of the first connection, deliberately stays silent.
It owns no socket, endpoint or route. A bounded wait and an explicit
join return the app sid to the driver before done, keep and departure.
The driver holds no table mutex across a socket wait or thread join.

On the guest, the original Inbox Tries.note and keep methods process
synthetic device 1. Trying comes from Link.tried before admission.
The test supplies Failed for a connected but silent app session and
checks that the next scheduled dial replaces it with Trying. Repeated
notes must preserve the original timestamp. After reconnect, the test
keeps the advanced app clock so an Inbox event cannot go backwards.
The completed exchange removes the synthetic attempt exactly once.

The assertion uses the actual Tries storage and methods. The full
Inbox view stays outside the test. The fixture supplies the failure classification in place
of running a vault-dependent app flow. Real identities, credentials,
production activation and the secure-session layer stay outside it.

Patched Linux Blood 0.0.25 passed the native case once in each mode.
Both traces recorded 15 native host thread starts, consistent with
five reader, writer and responder groups. Only the client and server
socket owners performed UDP I/O, all on localhost. The debug client
sent and received 2,707 and 1,620 bytes, then 2,648 and 1,621.
Release totals were 2,707 and 1,621, then 2,648 and 1,615. Each
server's corresponding counters matched exactly.

## Closed app channel after a truncated QR frame

The paired worker check now sends one open frame on the original
app.link.Channel and acknowledges its pump batch before injecting a
truncated reply. The next send uses that same channel with frame
number one. The unchanged Channel.send_open method must return the
actual app.call.OTHER fault with reason "Connection closed". The test
requires sent to remain one, got to remain zero and the pump to have
neither data nor a FIN queued. The separate sync stream still works,
and new workers can reuse the app names on fresh handles.

Linux Blood 0.0.25 passed both --consumer cases in debug and release.
Neither trace opened an Internet socket. This is the existing app
open-frame slice, with no secure-session substitutes.

## App fault at the native guest's timeout

The guest now retains the actual app.link.Channel that sent its open
request. The silent host has already read that request. When the
10-second app deadline expires, the guest observes Link.over and no
reply. Before Link.done or Link.keep removes the session, it attempts
another Channel.send_open at the next frame number. The original
method must raise app.call.OTHER with reason "Connection closed".
It must leave sent at one and got at zero. The transport pump must
be idle after removal, with no extra bytes or FIN to dispatch.

The test records Failed only after checking the app's exact fault.
It still supplies that Inbox classification. In the full app, Failed
is a Run field default and auto.one also depends on device, vault and
secure-session operations. This check invokes none of those and
does not substitute any session operations. The scheduled same-round
retry must still complete both exchanges on the new connection.

Patched Linux Blood 0.0.25 passed this native test in debug and
release. The first connection recorded 2,707 client bytes sent
and 1,621 received in debug, 2,707 and 1,620 in release. Both
reconnects recorded 2,648 sent and 1,588 received. Traces showed
equal server totals, localhost UDP only and 15 host thread starts.

## Inbox wording on an unanswered dial

The --consumer runner now stages the real app's Try.line, hint and
Words lookup methods along with its OS rules and the checked-in
web-demo/page/words.pack. Only the disposable test workspace gets
these files. The test never loads a device name or calls pairing,
identity or vault routines.

A single desired device goes unanswered. The normal SyncGuest
scheduler still reports trying at 9,999 ms and no answer at 10,000.
The fixture translates that state into a Tries.note entry, supplies
a fixed display time and calls the Inbox line and hint functions.
It checks the no-answer message and instruction in all 11 languages
under the Mac, iOS, Android, Linux and Windows wording rules. None
of the 50 non-English combinations may fall back to English. Changing
languages and repeating a note must preserve both the original time
and the 50 seconds left before the next dial. The next attempt at
60,000 ms must clear the old time and no-answer hint.

Patched Linux Blood 0.0.25 passed all three isolated --consumer
cases in both debug and release. Neither trace opened an Internet
socket. The 55 combinations exercise application text selection on
Linux. Device layouts and native accessibility remain untested here.

## Language switch at the native recovery boundary

The native guest loads French via the app's language picker using
fr-CA and the same packaged translations. Trying must read
“Connexion…” with no old timestamp and no lingering failure hint.
After the silent stream's actual closed-channel fault, the fixture
uses the existing Failed record and supplies the same fixed display
time as in the isolated test. Try.line and hint must switch from
“Failed, 10:24” and “Tries again every minute.” to
“Échec, 10:24” and “Nouvel essai toutes les minutes.” Switching back
must restore the English line without changing the record's time.

The app scheduler must still report a one-millisecond wait both before
and after that language switch at 59,999 simulated milliseconds. The
new attempt removes the old display time. Completed exchanges must
clear the record and leave the connected Inbox hint empty. This covers
the app's text methods with a synthetic time and no real device name.

Patched Linux Blood 0.0.25 passed the native test once per mode.
The debug guest sent and received 2,711 and 1,621 bytes in the
first generation, then 2,648 and 1,588. Release recorded 2,770
and 1,825, then 2,794 and 1,593. Both traces showed matching peer
totals, 15 host thread starts and only localhost UDP traffic.

### Offline app frame library on Linux and WebAssembly

The private test under `checks/net/iroh/frame-abi` builds a reusable
single-frame ABI. The isolated workspace takes the original node package,
stream `app.blood` and `frames.blood`, and the exact prefix of
`owner.blood` ending before the QUIC runner. Each call supplies a fresh
synthetic incoming Sync ticket, an app handle and the real QueuedOwner
and PumpWorker. The test clock is fixed and rejects sleeps. Encoding
calls `send_frame` and drains the output pump. Decoding supplies the
input and EOF to the pump and requires `receive_frame` to return one
frame followed by End. The byte buffers take the place of the network.

With patched Blood 0.0.25 (store vintage e480e909), a C compiler, GNU
binutils, wasm-ld 19 and Node 24, set BLOOD_WASM_LD to the linker if
needed. In a private scratch directory outside the repository, choose
a fresh output path. Run from the repository root.

```sh
out=$(mktemp -d)/frame
bash checks/net/iroh/frame-abi/build.sh "$out"
bash checks/net/iroh/frame-abi/check.sh "$out"
```

Use the generated `frame_probe.h` and disjoint input and output buffers.
`iroh_frame` mode 1 encodes and mode 0 decodes. The return value is
the written byte count, -1 for invalid input, -2 for insufficient
output room or -3 for a local owner failure. Check the native trap code
immediately because zero is also a valid empty payload length.

The Linux x86-64 and wasm32-unknown-unknown release builds with
`--opt z --emit cdylib` passed 40 calls. Each sender's bytes matched
an independently constructed big-endian length and payload and went
directly to the other build's decoder. Cases included empty, binary,
the synthetic reply sync JSON from the consumer test and 1 MiB.
The readers rejected missing, partial, oversized, duplicate and trailing
frames. Both targets rejected short output buffers without writing
anything and passed a fresh exchange after the errors. The C caller
uses a new process per call. The WebAssembly instance is reused.
The network syscall trace of the check showed local Unix socket
pairs for subprocess pipes, no IP sockets, binds or connections.

| Target | File bytes as emitted | Required dynamic libraries or imports |
| --- | ---: | --- |
| Linux x86-64 | 313,520 | libc.so.6 and ld-linux-x86-64.so.2 |
| WebAssembly | 57,476 | None |
| Android ARM64 | 269,952 | libdl.so and libc.so |

The Android row is cross-build and inspection only. With ANDROID_NDK_HOME
pointing to r29, run the following in the same output directory.

```sh
BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_JOBS=1 blood build frame_probe \
  --target android-arm64 --emit cdylib --release --opt z \
  --emit-header frame_probe-android.h -o libframe_probe-android.so
readelf -h -d --dyn-syms --wide libframe_probe-android.so
```

The ELF was AArch64 with the global iroh_frame function. The generated
headers differed only in the filename-derived include guard. No Android
device executed the artifact. The C and JavaScript callers are test
tools only. The sizes cover only this Blood framing adapter including
its runtime. They exclude QUIC, relay, identity, discovery, app message
processing and the rest of the app. Production activation is unchanged.

### App reader across the two framing libraries

The reader-only result below is from 64b5f1df. Use `--consumer` on both
commands above with that revision to reproduce it. Current builds of
this option also exercise the app writer as described below.
The optional export `iroh_error_reason` first runs the same queue and
frame decoder. It then calls the unchanged `app.link.read`, `In.t` and
`In.maybe` methods from the existing open-message consumer slice.
It returns the UTF-8 reason of a synthetic error or -4 for an invalid
message. Framing and capacity errors keep their original codes.
The slice uses `checks/net/iroh/server/consumer.sh --packages` with
the repository root as its first argument. No Inbox or secure session
is involved.

On patched Blood 0.0.25 the release versions passed 76 calls in total,
including the 40 framing checks and 36 additional operations across
Linux x86-64 and WebAssembly in both directions. Each sender wrapped
synthetic bytes with the actual frame writer. The other target decoded
them and exercised the app reader for complete frames. Checks included
missing and non-text reasons, a different message kind, non-object
JSON, invalid JSON, a short output buffer and a truncated frame. An
escaped Unicode response succeeded after the failures. The syscall
trace showed no IP activity. The default libraries passed all 40
original checks again with the updated callers.

The reader builds measured 338,096 bytes on Linux (+24,576) and
94,113 bytes on WebAssembly (+36,637). Linux required the same two
system libraries, and WebAssembly still had no imports. These are
isolated test adapters. The sender receives JSON bytes from test code.
This run covers neither device deployment nor live protocol negotiation.

### App writer and reader across the two framing libraries

Pass `--consumer` after a fresh output path to both build.sh and
check.sh. The test now also exports `iroh_error_frame`. For these
additional cases the caller supplies only a synthetic UTF-8 reason.
The unmodified app methods `message`, `Out.text` and `Channel.send_open`
create the JSON. A test-only Link layer captures the first send for
the designated local channel. It requires frame index zero and the
guest side. No session or transport is started by this layer.

The existing queue writer frames the captured bytes. The caller checks
the entire emitted frame against the length and JSON produced separately
in JavaScript. The peer build decodes the actual output with the app
reader and checks the original reason byte for byte. This passed both
ways for an empty reason, the sync reply, Unicode with quotes, newline
and backslash, and 16 KiB of text forcing the writer to grow its buffer.
Invalid UTF-8, insufficient capacity and both input and serialized
message size limits failed without writing caller output.

Patched Blood 0.0.25 release passed 100 calls including the 76 earlier
checks. The default framing test passed all 40 checks again. The syscall
trace showed no IP traffic. Linux x86-64 measured 350,384 bytes with
libc.so.6 and ld-linux-x86-64.so.2. WebAssembly measured 150,666 bytes
with no imports.

Cross-building the reader alone with Android NDK r29 produced a
293,664-byte ARM64 library. The combined build measured 302,304
bytes and exported iroh_frame, iroh_error_frame and iroh_error_reason.
Both required libdl.so and libc.so. Both generated headers matched
their respective Linux versions after normalizing the include guards.
The ELF inspection does not establish Android execution. These sizes
cover the isolated adapters only and say nothing about the complete
transport. QUIC, peer discovery, pairing and live activation remain
outside this check.

### Backpressure on established app streams

`Established.try_send` is an opt-in admission result for a serialized
offline owner. None rejects an unknown session, wrong side or wrong
frame index. A matching submission reports the existing FrameAdmission.
Only Full permits retrying the same complete frame later. Queued consumes
the index and transfers a complete copy to the writer, with no delivery
guarantee. Never replay that frame on a later disconnect. TooLarge rejects
the payload. Closed ends this writer. The boolean `Established.send`
API still accepts only Queued. The app's Link contract is unchanged.

The new `checks/net/iroh/stream/run.sh --consumer` case uses two real
Established owners with paired, in-memory pumps. Each endpoint has one
stream slot, a one-frame application queue and a seven-byte pump limit.
The first generation ends after two bytes of a length prefix. The peer
delivers no JSON, reports closure and rejects another write. The next
generation rejects a completion held from the first ticket.

Both senders withhold transport progress until admission reports Full.
The test then forwards at most three bytes per turn and holds the app
readers until both receivers have applied backpressure. It pauses the
writer on a zero-byte completion and resumes with writable. The offline
Link layer records the last admission under its mutex. After a failed
Channel.send_open, only Full allows another attempt at the same index.
The original writer and reader deliver 24 numbered synthetic errors
per direction in order, with neither repeats nor partial frames, followed
by FIN in both directions. No provider, live endpoint, negotiation or app
startup path participates. Production callers still see a boolean and
do not automatically retry a full queue.

Patched Linux Blood 0.0.25 ran all four open-app consumer tests in
debug and release. A second run in each staged workspace with
BLOOD_NO_VERDICT_CACHE=1 and the additional `established app sessions`
boolean API test passed five of five in each mode. The syscall traces
showed no IP traffic. The stream test workspace supplies a synthetic
QUIC package. This check exercises byte queues, not QUIC networking.

### Per-device frame admission under pressure

`SyncSessions.try_send` and `SyncGuest.try_send` preserve the optional
Established admission result. The table resolves only announced,
non-leaving session names. Wrong names, sides and sequence numbers
return None. The guest does not move a rejected write to another
device or attempt. Existing boolean send methods accept only Queued.

The transport-layer test deliberately holds the first five bytes of a
six-byte frame in flight. A second frame occupies the one-item queue.
A third returns Full without advancing the index. While blocked, another
device sends and drains through FIN. Removing that device invalidates its
name. The first device must still report Full until its own writer makes
space. The test checks the complete output across the split, retries the
third frame once and requires exactly one copy before FIN. It also checks
that the boolean call remains false on Full. No app layer participates
in this test.

Patched Linux Blood 0.0.25 ran the following separately in debug and
release using `checks/net/iroh/stream/run.sh`.

- `--server -k "guest bounds" -k "automatic sync"` passed all five
  transport cases in each mode.
- `--consumer` passed all four app-facing cases in each mode. These
  exercise the original app methods with offline adapters. The duplex
  retry case uses Established directly. It does not prove a production
  app caller consumes the new guest result.

All four traces showed no IP activity. App activation, scheduling and
the on-wire format are unchanged.

### App pressure across independent sync registries

A follow-up consumer case binds the original open-message caller to an
offline SyncGuest and SyncSessions through separate local Link bindings.
Each registry starts with its own node and connection, giving both sides
the same local session name. Neither binding chooses the registry by
that name. A crossed host flag fails without advancing either index.

With progress withheld, both app senders reach Full. Each retries only
the unaccepted message at its original index. Four differently tagged
synthetic errors per direction traverse the segmented pumps and reach
the original app reader in order. After the guest retires, its binding
rejects another send. The host observes FIN and can still send one last
reply. The test inspects that final frame at the host pump with the app
reader. It does not claim delivery of the reply to the retired guest.

The admission-aware bindings are confined to the test. The real app
Link interface and production transport selection are unchanged.
Patched Linux Blood 0.0.25 passed all five selected `--consumer`
cases in debug and release. Both traces showed no IP traffic.

### Bounded sends from a shared offline owner

`iroh_server.bounded_guest_send` and `bounded_table_send` accept an
existing shared guest or sync table, the Link send arguments and a
caller-owned CancelSource. The default performs one nonblocking mutex
and queue attempt. Use that form on the UI and on any thread driving
the transport. The owner must remain bound to the same registry.

Only an independent app worker may supply the optional absolute
monotonic deadline in nanoseconds. A busy mutex or Full admission
allows a retry, with the lock released before sleeping. The wait uses
saturating subtraction, is capped at one millisecond per turn and
stops if the clock fails to advance. A past deadline, cancelled
source or task scope, missing session, bad index, invalid size or
closed writer returns false. A queued frame returns true even if
cancellation races the successful enqueue. The caller retains its
buffer until return and must serialize submissions for each stream.
This API neither adds a backlog nor changes the existing Link contract.

The test runs the original Channel.send_open in an independent worker
against a full guest queue. A synthetic clock two nanoseconds below
u64.MAX checks sleep clamping. A deadline and explicit cancellation
each leave index 2 untouched. While the worker is parked the test owner
acquires the guest mutex and sends another device's frames through
the table. Once capacity returns the app reader observes exactly one
new error frame. The test also holds the guest mutex on another task
and requires a default poll to return before the holder releases it.

Patched Linux Blood 0.0.25 passed all six selected consumer tests in
debug and release. Both traces showed no IP traffic. The adapter
lives under the offline server package. Only test code binds it to
the original app methods. No shipped provider or UI thread uses it.

### Avoid copying refused frames

The offline FramePort records its channel capacity. After rejecting
oversized frames, the sole app sender checks for a closed or full
channel before copying the borrowed payload. A full snapshot checks
closure again so a stopped writer is not treated as retryable. The
actual try_send still decides success. If the channel closes during
the copy or the final offer fails, the rejected copy is wiped.

The frame-port case uses a fixed 1 MiB synthetic buffer with the
writer deliberately idle and the queue at capacity. It measures the
calling thread's heap allocation counter before and after 32 Full
returns, then closes the output and repeats for 32 Closed returns.
The worker race case retains a single app owner. Across 24 generations
the app sends while the independent writer drains or releases the port.
The test checks the permitted results for each race and the entire
drained byte stream and FIN. A cancelled writer must leave no bytes
in the transport pump.

Patched Linux Blood 0.0.25 ran the six open-app tests and three
frame-port tests together with `checks/net/iroh/stream/run.sh
--consumer -k "frame port"`. All nine passed in both debug and
release. Both measured zero additional heap allocations across the
two loops. In a separate debug control using the previous FramePort
from f31708f4 with only the expected counts changed, the same test
passed with 32 allocations per loop. The traces contained no IP
activity. These per-thread counts describe known full and closed
ports. A close racing an otherwise admissible copy can still allocate.

### Carry the registry across a delayed retry

The previous offline send adapter relied on the caller leaving a
shared owner bound to one app registry for the entire operation.
Registry-local stream handles can repeat when an owner is replaced.
Checking a session name, side and frame number alone cannot distinguish
that replacement.

The two optional bounded send functions now require the registry
handle captured when the channel was created. Each attempt checks it
under the same mutex as admission, even when the initial attempt
only saw a busy mutex. The new `poll_guest_frame` and
`poll_table_frame` use the same check and a single nonblocking poll
so an old reader cannot take a replacement owner's response. The
registry argument is local. The app Link contract, session names,
wire bytes and startup remain unchanged.

The synthetic test creates two app registries and two replacements
with equal numeric handles. It captures an old reply, starts a
Channel.send_open on an independent worker, forces initial lock
contention and replaces both owners while the sender waits. The
replacement issues the same local session name and starts at the
same frame number. The guarded sender must report failure on wake.
Both an old host send and a late transport completion must fail.
Only the replacement ticket can carry the fresh request and reply.
The app reader checks both payloads across the two in-memory pumps.

Patched Linux Blood 0.0.25 passed seven of seven `--consumer` tests in
each of debug and release. A separate debug control reused the exact
adapter and guest sources from 8af1a513 with the former call signatures.
The control expected the old delayed send to return true and required
the original app reader to find its synthetic error on the replacement
pump. That expectation was confirmed. It deliberately violated the
former adapter's same-registry precondition in a disposable test.
All three traces showed no IP activity. No production Link caller is
bound to this offline adapter.

The separate offline `checks/net/iroh/server/check-source.sh` gate
reported `ok: check` for the same server sources with real vendored
dependencies and verify from the pinned compiler checkout. Its trace
also showed no IP traffic. This is a static dependency check only.

### Native stream restart across the app frame ABI

A separate Blood executable could remove a session with
`SyncSessions.depart` but could not consume its linear result. A direct
pattern match on `Departing` failed with `privacy_violation` outside the
server package. The new consuming method `Departing.close` joins the
existing frame workers, releases their stream and returns the original
session close result. Apply any retry report before closing. SyncGuest
uses the same method for retirement and shutdown.

To reproduce on Linux with patched Blood 0.0.25, use a fresh output path
and the existing offline compiler environment.

```sh
out="$(mktemp -d)/probe"
bash checks/net/iroh/frame-abi/build.sh "$out" --consumer
bash checks/net/iroh/frame-abi/restart.sh "$out" debug
bash checks/net/iroh/frame-abi/restart.sh "$out" release
```

The Node test calls the WebAssembly app sender twice, then passes the
two unmodified synthetic open-error frames through stdin. Nine bytes of
test metadata select the native role, first frame size and cut point.
They never enter the transport. In each child process a single registry,
node and seven-byte pump serve two consecutive streams with one slot.
The first stream ends after two header bytes, exactly at the end of the
header, inside UTF-8 or one byte before the end. No partial message can
be read or answered. The guest exercises a same-round retry using
simulated time. The host checks both failed and clean close results.

After slot reuse the old ticket cannot deliver the delayed suffix or EOF
and the old session cannot send or receive. The new session receives
three-byte chunks, reads the message with `app.link.read` and replies
through `Channel.send_open` and the bounded send adapter. WebAssembly
reads the native reply collected from batches of at most five bytes and
checks the exact reason including escaped text.

The debug and release Linux x86-64 peers each passed eight restarts
(four cuts in both roles) and the runner reported 108 checked calls per
mode including the eight final decodes. Both used the same existing
release framing probes after source comparison, 150,666 bytes for
wasm32 with zero imports and 350,384 bytes for the Linux shared library.
The workers run on Linux. This test does not establish browser transport,
QUIC interoperability, authentication, discovery or production startup.

The existing app consumer, guest bounds and automatic sync regressions
passed 12 of 12 in each mode with the same server changes. The separate
offline server check reported `ok: check` against vendored dependencies.
The two restart runs, both regression runs and the source check showed
no IP activity in their network syscall traces.

### Protect the initial announcement and close event

The optional shared sync adapter now polls `met` and `over` with the same
registry check as the bounded sender and frame reader. The check and
the poll share one try-lock. A busy caller or mismatched registry sees
no announcement and no closure indication. Poll again on a later turn.
The directly owned SyncGuest and SyncSessions APIs are unchanged.

A disposable debug control used the original offline Bound layer from
02f6a9e0 with two distinct live registry handles and the same mutex.
In all eight restart cases the mismatched binding could take the first
announcement, leaving none for the correct caller, and could see the
interrupted stream's end. This deliberately supplied a wrong binding to
the test layer. It does not describe a running production client.

The revised Linux peer tests each role with its mutex already held,
then tries the unrelated registry before claiming each generation
through the correct binding. Only the latter sees an announcement,
exactly once. Only the matching binding reports the interrupted stream
as over. These checks run inside the same WebAssembly restart commands
above and keep the exact app request and reply checks.

On patched Linux Blood 0.0.25 the revised peers each passed eight
restarts and the runner reported 108 checked frame calls in both debug
and release. The control and both revised runs showed no IP activity.
The server code used in these runs was the offline subset selected by
`restart.sh`. No live transport or app startup was enabled.
