# Selecting a home relay offline

This is the report and selection part of [the relay plan](../iroh-wire.md).
It does no I/O. It has no keys, provider, default relay addresses or app
configuration. The measurements in the tests are synthetic.

Keep one `iroh_relay.Home` per endpoint and serialize its operations. Pass
a small, trusted set of parsed relay URLs, a monotonic start time and an
exclusive deadline to `refresh`. Refresh the same object whenever the
network or configured set changes. Never send a token to a different
endpoint. The report preserves the advertised DNS dot and path, merges
duplicates with identical advertised spelling, and skips cleartext
addresses outside loopback.

1. Call `next` at dispatch until it returns no more work. It returns the
   probe token and either the base relay URL for address discovery or
   the exact ping URL for an HTTP GET. The caller owns the requests.
   When IP discovery is enabled, ping becomes eligible 200 ms after
   the round starts. Relay-only mode can ping immediately.
2. Return each result through `answer`. Only an observed address or
   a 2xx ping contributes a duration. Do not follow redirects. Report a
   failed request as `.Failed`. Callback order does not decide ties.
3. After events, call `finish`. If it returns false, wait for replies
   or the timer from `wake`. Once complete, cancel any unfinished work.
   Use `best` to read the fastest measured relay. If none answered,
   the report has no preference.
4. Use `failed` with the selected choice when that home cannot be used.
   Read `best` again for the next measured candidate. Ordinary retry
   and keepalive timing still belong to `Stay`.

The stagger and probe types follow the wire notes. Earliest duration,
configured order for ties and dropping a failed choice are local selection
policies. No claim of exact upstream ranking or live connectivity is made.

Run `checks/net/iroh/home.sh` with the pinned compiler and its std store.
On December 29 the patched 0.0.25 compiler at `f81cf33e` passed five
native reports in debug and release on Linux. A separate copy without
the network generation check executed and failed the stale reply test.
The live socket owner, address observation, remote HTTP dispatch and app
activation remain separate.

## HTTP loopback

Create a report with `iroh_relay.Home.new()`. For each HTTP probe retain
the token and use `ping_request()` on the corresponding configured
**base** URL. The target from `next()` already includes the ping suffix.
Use a fresh `iroh_relay.PingReply.new()` for each connection. Feed
received HTTP/1.x bytes to `receive` until it returns a result. Forward
that once to `answer`, then discard the connection and any body. Report
`.Failed` for an incomplete response on EOF, timeout or I/O error. The
caller owns the deadline and must discard late operations after a refresh.

The probe accepts a single UTF-8 head up to 16 KiB including the blank
line. It uses the relay authority spelling for Host. It does not follow
redirects, decode bodies, support connection reuse or handle intermediate
1xx responses. Only the 2xx statuses can contribute to selection.

Run `bash checks/net/iroh/home-ping/run.sh` with the same compiler.
The harness runs one synthetic HTTP endpoint on an ephemeral IPv4
loopback port. A separate Blood process performs four GETs and reads
at most seven bytes at a time. It must reject a redirect, a 503 and a
truncated 200 before selecting the complete 204 and then retiring that
choice. The test is serial and the harness supplies the process timeout.
It makes no TLS connection and does not start an iroh relay or peer.

On December 29, Linux with patched 0.0.25 at `f81cf33e` and the matching
`e480e909` store passed 8/8 native cases and all four loopback checks in
both development and release. A separate trace of the development client
recorded four connections to 127.0.0.1. Replacing the final 204 with 503
made that client exit 5 as expected.
