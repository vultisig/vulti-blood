// The page's part of linking with devices elsewhere: it opens the WebSockets to iroh's relays that the module asks for, and carries whole messages between them
// and the module (blood/web/far.blood). What is in them is encrypted by the module, for the other device alone; the relay sees who speaks with whom, and how much.
// Nothing runs and nobody is asked until `to` gets relays. Only one tab links at a time.

/// `turned`: the app is to look at what came. `told`: whether a relay is there, when that changes.
export function link(e, world, id, block, turned, told) {
  const sockets = new Map(), enc = new TextEncoder(), dec = new TextDecoder()
  let on = false, up = false, timer = 0, soon = 0, last = 0, letGo = null, gone = null, asked = 0, before = Promise.resolve()

  function put(n, what, n2, bytes) {
    const p = block('link', bytes.length || 1)
    new Uint8Array(e.memory.buffer, p, bytes.length).set(bytes)
    e.vd_link_in(world, id, n, what, n2, p, bytes.length, performance.now())
  }
  const none = new Uint8Array(0)

  function open(n, url) {
    let w
    // A policy that does not name the host, or a browser without a network, says so here or by `onclose`.
    try { w = new WebSocket(url, ['iroh-relay-v3', 'iroh-relay-v2', 'iroh-relay-v1']) } catch { queueMicrotask(() => { if (on) { put(n, 2, 0, none); came() } }); return }
    w.binaryType = 'arraybuffer'
    sockets.set(n, w)
    w.onopen = () => { if (sockets.get(n) === w) { put(n, 0, 0, enc.encode(w.protocol)); came() } }
    w.onmessage = m => {
      if (sockets.get(n) !== w) return
      // Text is no message of a relay's.
      if (typeof m.data === 'string') { sockets.delete(n); w.close(); put(n, 2, 0, none) } else put(n, 1, 0, new Uint8Array(m.data))
      came()
    }
    w.onclose = () => { if (sockets.get(n) === w) { sockets.delete(n); put(n, 2, 0, none); came() } }
  }

  /// What came is given to QUIC once this task is over, several at once; the app looks at it no more than every 20 ms, for each look draws.
  function came() { if (!soon) soon = setTimeout(() => { soon = 0; turn(); const now = performance.now(); if (now - last >= 20) { last = now; turned() } else if (!timer) plan(20 - (now - last), true) }, 0) }

  function plan(ms, look) {
    clearTimeout(timer)
    timer = setTimeout(() => { timer = 0; turn(); if (look) { last = performance.now(); turned() } }, ms)
  }

  function turn() {
    if (!on) return
    for (const [n, w] of sockets) if (w.readyState === 1) e.vd_link_in(world, id, n, 3, w.bufferedAmount, block('link', 1), 0, performance.now())
    e.vd_link_turn(world, id, performance.now(), block('size', 12), 3)
    const [acts, there, wait] = new Uint32Array(e.memory.buffer, block('size', 12), 3)
    act(acts)
    if (!!there !== up) { up = !!there; told(up); came() }
    if (!timer) plan(Math.max(1, wait), wait < 1000)
  }

  function act(count) {
    for (let i = 0; i < count; i++) {
      const head = () => new Uint32Array(e.memory.buffer, block('size', 12), 3)
      if (!e.vd_link_act(world, id, block('size', 12), 3, block('linkout', 1), room())) { if (!head()[0]) return; block('linkout', head()[2]); outs = head()[2]; if (!e.vd_link_act(world, id, block('size', 12), 3, block('linkout', 1), room())) return }
      const [kind, n, len] = head(), at = block('linkout', 1), w = sockets.get(n)
      if (kind === 1) open(n, dec.decode(new Uint8Array(e.memory.buffer, at, len)))
      else if (kind === 3) { sockets.delete(n); w?.close() }
      else if (w?.readyState === 1) {
        const all = new Uint8Array(e.memory.buffer, at, len), v = new DataView(e.memory.buffer, at, len)
        for (let k = 0; k < len;) { const m = v.getUint32(k); w.send(all.slice(k + 4, k + 4 + m)); k += 4 + m }
      }
    }
  }
  let outs = 0
  const room = () => Math.max(256, outs)

  const online = () => { if (on) { e.vd_link_in(world, id, 0, 4, 0, block('link', 1), 0, performance.now()); came() } }
  addEventListener('online', online)

  return {
    get on() { return on },
    turn,
    /// True: it is as was asked. False: another tab links already, the module refused, or it was asked otherwise meanwhile. One at a time, and
    /// the last word counts: an on that waited for the lock looks again whether it is still wanted.
    to(urls) {
      const mine = ++asked, now = before.then(() => set(urls, () => mine === asked))
      before = now.catch(() => {})
      return now
    },
  }

  async function set(urls, wanted) {
    const want = urls.length > 0
    if (want && !wanted()) return false
    if (want && !letGo && navigator.locks) {
      const mine = await new Promise(got => { gone = navigator.locks.request('vulti-link', { ifAvailable: true }, l => { got(!!l); return l ? new Promise(done => { letGo = done }) : undefined }).catch(() => got(false)) })
      if (!mine) return false
      if (!wanted()) { await free(); return false }
    }
    clearTimeout(timer); timer = 0
    // The goodbye goes out by the old sockets first.
    const b = enc.encode(urls.join('\n')), p = block('link', b.length || 1)
    new Uint8Array(e.memory.buffer, p, b.length).set(b)
    const ok = !!e.vd_link(world, id, p, b.length, performance.now())
    if (on) { e.vd_link_turn(world, id, performance.now(), block('size', 12), 3); act(1000) }
    for (const [n, w] of sockets) { sockets.delete(n); w.close() }
    on = want && ok
    if (up) { up = false; told(false) }
    if (on) turn(); else await free()
    return ok
  }

  /// The lock is free for whoever asks next, this tab too.
  async function free() { if (letGo) { letGo(); letGo = null; await gone } }
}
