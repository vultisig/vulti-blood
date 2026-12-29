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
The live socket owner, address observation, HTTP dispatch and app
activation remain separate.
