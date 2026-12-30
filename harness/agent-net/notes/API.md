# blood/helpers/agent: public functions (updated 2026-12-25)

## The remote agent (vulti-agent, 13 tools). UNCHANGED, stays as it is.
Namespace `agent`. You provide the services `Core` (vault, network, crypto) and `Files` (`OnDisk` is there).
- `Agent.new(move dir: str, move name: str, move version: str) -> Agent needs {Core, Files}`
- `Agent.start(mut a) needs {Core, Files} fails {Failed}`: automatic sync on
- `Agent.handle(mut a, line: [u8], mut out: Bytes) -> Option<Waiting>`: one JSON-RPC line; reply in `out` (empty: none), or a request that waits for the owner
- `Agent.answered(mut a, w: Waiting, mut out: Bytes) -> bool`: looks at a waiting one again; true: reply in `out`
- `serve(mut a, input: Fd, output: Fd) needs {Core, Files, Libc}`: MCP over stdio until the input ends
- `Agent.close(move a)`: stops sync, wipes
- `block(n)`, `add(mut out, bytes)`, `add_json(mut out, bytes)`: buffers that are wiped when outgrown
- `Core.call(request: [u8]) -> Bytes`: framing is at the top of core.blood; the calls it must answer are those in harness/helpers/src/core.rs

## The desktop's 20 tools (rotations). Done; namespace `agent.desk`
Not needed for the remote agent; nothing above depends on it. You provide the service `Host` (`call(request: [u8]) -> Bytes`; requests: seam/helpers_agent_desk.h). One thread.
- `Desk.new(move version: str) -> Desk` (linear), `Desk.close(move d)`: wipes
- `Desk.message(mut d, body: [u8], now: u64) -> Turn needs {Host}`: one JSON-RPC message; `now` in ms
- `Desk.page(mut d, host: [u8], now) -> Turn needs {Host}`: a page has a password form; fields for the fill, or empty
- `Desk.answer(mut d, move c: Call, answer: [u8], now) -> Turn needs {Host}`: the answer to a call that waits
- `Desk.give_up(mut d, move c: Call)`
- `enum Turn { Reply(Bytes), Page(Bytes), Ended, Waits(Call) }`; `Call.question(c) -> [u8]`: ask | confirm | password | propose
- `Desk.end_access(mut d, now) needs {Host}`, `Desk.locked(mut d)`
- `Desk.filled(mut d, rotation: [u8], move report: Report, now)`
- `Desk.kept(d) -> Option<Kept>`, `Desk.restore(mut d, move kept, now) -> bool`, `Desk.take_changed(mut d) -> bool`
