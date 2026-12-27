// The wasm module and its devices: events in, frames out. What the module asks of a system is given here, and nothing leaves
// the page: random bytes are crypto.getRandomValues, the clock is Date, files and messages stay in the module's memory.
import { advance, drawFrame, missing } from './draw.js?v=07aa777e'

const enc = new TextEncoder(), dec = new TextDecoder()
export const EV = { tick: 1, resize: 2, move: 3, down: 4, up: 5, scroll: 6, key: 7, blur: 12 }
const lines = all => all.filter(l => l && !l.startsWith('200\t'))
const PLANES = [['quads', 80, 0], ['runs', 64, 1], ['icons', 48, 2], ['strokes', 64, 3], ['images', 64, 4], ['clips', 32, 5]]

/// What a module asks of the page. `x`: its exports, once they are there. `reached`: gets the name of a call for a system's window:
/// there is none here (`Window.headless`), so none may be reached.
export function given(module, x, reached = new Set()) {
  const own = {
    getentropy(p, n) { crypto.getRandomValues(new Uint8Array(x().memory.buffer, p >>> 0, n >>> 0)); return 0 },
    pg_seconds: () => Date.now() / 1000,
    pg_advance: advance,
    sin: Math.sin, cos: Math.cos, exp: Math.exp, pow: Math.pow,
    cosf: Math.cos, expf: Math.exp, logf: Math.log, powf: Math.pow, hypotf: Math.hypot,
  }
  const imports = {}
  for (const i of WebAssembly.Module.imports(module)) (imports[i.module] ||= {})[i.name] = own[i.name] || (() => { reached.add(i.name); return 0 })
  return imports
}

/// `module`: compiled.
export async function start(module) {
  let e
  const mem = () => new Uint8Array(e.memory.buffer), reached = new Set()
  e = (await WebAssembly.instantiate(module, given(module, () => e, reached))).exports
  e.__wasm_call_ctors?.()

  const room = new Map()
  /// A block of the module's memory by a name, at least `n` bytes.
  function block(name, n) {
    let b = room.get(name)
    if (!b || b.n < n) {
      if (b) e.blood_free(b.p, b.n)
      const size = Math.max(256, n * 2)
      b = { p: e.blood_alloc(size, 16) >>> 0, n: size }
      if (!b.p) throw Error('out of memory')
      room.set(name, b)
    }
    return b.p
  }
  const give = (name, text) => { const b = enc.encode(text), p = block(name, b.length || 1); mem().set(b, p); return [p, b.length] }

  let world = e.vd_open()
  if (!world) throw Error('no room for the demo')
  return {
    exports: e, reached, missing,
    get bytes() { return e.memory.buffer.byteLength },
    close() { e.vd_close(world); world = 0n },
    /// The sketch of a watch: its picture is made by the same toolkit, and nothing is behind it.
    watch(canvas) { return device(100, canvas, 198, 242, true) },
    device(name, canvas, width, height, dark, still) {
      const [p, n] = give('name', name)
      const id = e.vd_add(world, p, n, width, height, dark ? 1 : 0, still ? 1 : 0)
      if (id < 0) throw Error('no room for ' + name)
      return device(id, canvas, width, height, dark)
    },
  }

  function device(id, canvas, width, height, dark) {
    const c = canvas.getContext('2d')
    const pictures = new Map()
    const d = { id, width, height, scale: 1, flags: 0, due: 0, open: false, entries: 0, code: false, vault: false, focus: null, frames: 0, ms: 0, last: 0, onclip: null, onstep: null, ontouch: null, onaway: null, onout: null, away: false, wants: 0, ticket: 0 }
    let alive = true, timer = 0, raf = 0, shown = ''
    const f = { back: dark ? '#120D08' : '#FFF8F4', text: null }

    function step(kind = 0, mods = 0, a = 0, b = 0) {
      if (!alive || !world) return
      const t0 = performance.now()
      const h = block('head', 128)
      if (e.vd_step(world, id, BigInt(Math.round(t0 * 1e6)), kind, mods, a, b, h, 32) !== 0) throw Error('the module refused a step')
      const w = new Uint32Array(e.memory.buffer, h, 32).slice(), r = new Float32Array(w.buffer)
      d.flags = w[7]; d.due = d.flags & 2 ? (w[8] + w[9] * 4294967296) / 1e6 : 0
      d.open = !!w[12]; d.entries = w[13]; d.code = !!w[14]; d.vault = !!w[15]
      d.focus = w[16] ? { x: r[17], y: r[18], w: r[19], h: r[20], field: !!w[22], id: BigInt(w[28]) << 32n | BigInt(w[27]) } : null
      if (w[23]) d.ontouch?.()
      d.wants = w[29]; d.ticket = w[30]
      const outs = w[31]
      d.hiding = !!w[24]
      if (w[26] && !d.away) { d.away = true; setTimeout(giveAway, 0) }
      // Room first for all of it: asking for more moves the module's memory.
      for (const [name, size, at] of PLANES) block(name, w[at] * size || 1)
      block('text', w[6] || 1)
      let same = 5381
      const mix = u8 => { const v = new Uint32Array(u8.buffer, u8.byteOffset, u8.byteLength >> 2); for (let i = 0; i < v.length; i++) same = (Math.imul(same, 33) ^ v[i]) | 0; for (let i = v.length * 4; i < u8.length; i++) same = (Math.imul(same, 33) ^ u8[i]) | 0 }
      for (const [name, size, at] of PLANES) {
        const n = e['vd_' + name](world, id, block(name, 1), w[at])
        f[name] = new Uint8Array(e.memory.buffer, block(name, 1), n * size)
        f['n' + name[0].toUpperCase() + name.slice(1)] = n
        mix(f[name])
      }
      f.text = new Uint8Array(e.memory.buffer, block('text', 1), e.vd_text(world, id, block('text', 1), w[6]))
      mix(f.text)
      for (let left = w[10]; left > 0; left--) picture()
      if (w[11]) { const p = block('clip', w[11]), n = e.vd_clip(world, id, p, w[11]); d.onclip?.(dec.decode(new Uint8Array(e.memory.buffer, p, n)), w[25]); mem().fill(0, p, p + n) }
      for (let i = 0; i < outs; i++) handOut()
      const key = `${same} ${d.scale} ${pictures.size}`
      if (key !== shown) {
        // The planes are looked at anew: a picture may have moved the memory.
        for (const [name, size] of PLANES) f[name] = new Uint8Array(e.memory.buffer, block(name, 1), f['n' + name[0].toUpperCase() + name.slice(1)] * size)
        f.text = new Uint8Array(e.memory.buffer, block('text', 1), f.text.length)
        drawFrame(c, f, width, height, d.scale, pictures)
        shown = key
        d.frames++
      }
      d.last = performance.now() - t0
      d.ms += d.last
      d.onstep?.()
      plan()
    }
    function picture() {
      const s = block('size', 12), n = e.vd_picture(world, id, s, 3, block('pixels', 1), 0)
      if (!n) return
      const p = block('pixels', n)
      e.vd_picture(world, id, s, 3, p, n)
      const [no, w, h] = new Uint32Array(e.memory.buffer, s, 3)
      const pic = new OffscreenCanvas(w, h)
      pic.getContext('2d').putImageData(new ImageData(new Uint8ClampedArray(e.memory.buffer, p, n).slice(), w, h), 0, 0)
      pictures.set(no, pic)
      mem().fill(0, p, p + n)
    }
    /// A key to be hidden in a picture: the job goes to the helpers, with that key alone.
    function giveAway() {
      if (!alive || !world) return
      const s = block('size', 16), k = block('secret', 16)
      let n = e.vd_away(world, id, s, 4, k, 16, 0, 0)
      const [no, gallery, w, h] = new Uint32Array(e.memory.buffer, s, 4), own = gallery === 0xffffffff
      if (own) { const p = block('pixels', w * h * 4); n = e.vd_away(world, id, block('size', 16), 4, block('secret', 16), 16, p, w * h * 4) }
      const take = (name, n) => { const a = new Uint8Array(e.memory.buffer, block(name, 1), n), c = a.slice(); a.fill(0); return c }
      const secret = take('secret', 16), rgba = own && n ? take('pixels', w * h * 4).buffer : null
      if (!n) { d.away = false; return }
      d.onaway?.({ no, gallery, w, h, rgba, secret })
    }
    /// A file or a text of the app for the visitor: its bytes leave the module here.
    function handOut() {
      const s = block('size', 12), at = (p, n) => new Uint8Array(e.memory.buffer, p, n)
      e.vd_out(world, id, s, 3, 0, 0, 0, 0)
      const [a, b] = new Uint32Array(e.memory.buffer, s, 2), p = block('name', a || 1), q = block('file', b || 1)
      if (!e.vd_out(world, id, block('size', 12), 3, p, a, q, b)) return
      const how = new Uint32Array(e.memory.buffer, block('size', 12), 3)[2]
      d.onout?.(dec.decode(at(p, a)), at(q, b).slice(), how)
      mem().fill(0, q, q + b)
    }
    /// When to look again: for the next frame of a motion; after one frame for work that waits; for a message of another
    /// device some times a second; for a code that ticks; and else not at all.
    function plan() {
      clearTimeout(timer); timer = 0
      if (!alive) return
      if (d.flags & 17) { if (!raf) raf = requestAnimationFrame(() => { raf = 0; d.flags & 16 ? (timer = setTimeout(step, 0)) : step() }); return }
      if (id === 100 && !(d.flags & 3)) return
      const now = performance.now(), at = Math.min(d.flags & 2 ? Math.max(0, d.due - now) : Infinity, d.flags & 4 ? 60 : Infinity, d.flags & 32 ? 200 : Infinity, d.flags & 8 ? 1000 - Date.now() % 1000 + 5 : Infinity, d.open ? 5000 : Infinity)
      if (at < Infinity) timer = setTimeout(step, at)
    }
    return Object.assign(d, {
      planes: f,
      step,
      /// What the helpers made of the job; `h` 0: no picture can hold the key; `rgba` null as well: they failed, and it is done here after all.
      hidden(id, w, h, rgba) { const n = rgba ? rgba.byteLength : 0, p = block('pixels', n || 1); if (n) mem().set(new Uint8Array(rgba), p); d.away = false; e.vd_hidden(world, d.id, id, w, h, p, n); mem().fill(0, p, p + n); step() },
      told(what) { e.vd_watch(world, what); step() },
      resize(scale, w = width, h = height) {
        if (w !== width || h !== height) { d.width = width = w; d.height = height = h; step(EV.resize, 0, Math.round(w * 16), Math.round(h * 16)) }
        d.scale = scale; canvas.width = Math.round(width * scale); canvas.height = Math.round(height * scale); shown = ''; step() },
      /// The app's whole view made and drawn anew, though nothing changed: for measure.cjs.
      anew() { shown = ''; step(EV.resize, 0, Math.round(width * 16), Math.round(height * 16)) },
      point(kind, x, y) { step(kind, 0, Math.round(x * 16), Math.round(y * 16)) },
      type(text) { const [p, n] = give('typed', text); e.vd_type(world, id, p, n); mem().fill(0, p, p + n); step() },
      scan(other) { const ok = e.vd_scan(world, id, other); step(); return !!ok },
      drop(bytes) { const n = bytes.byteLength, p = block('file', n || 1); mem().set(new Uint8Array(bytes), p); e.vd_drop(world, id, p, n); mem().fill(0, p, p + n); step() },
      /// The visitor's files over the device's window (0), away (1) or dropped (2), as the app hears of them on a Mac. `all`: [path, bytes]; `roots`: what
      /// was dropped, a file or a folder.
      files(phase, x, y, all = [], roots = []) {
        if (phase === 2) e.vd_given(world, id, 0, 0, 0, 0)
        for (const [path, b] of all) { const n = b.byteLength, p = block('file', n || 1), [q, m] = give('name', path); mem().set(new Uint8Array(b), p); e.vd_given(world, id, q, m, p, n); mem().fill(0, p, p + n) }
        const [q, m] = give('typed', roots.join('\n')); e.vd_files(world, id, phase, x, y, q, m); step()
      },
      chose(ticket, name, bytes) {
        const n = bytes ? bytes.byteLength : 0, p = block('file', n || 1), [q, m] = give('name', name || '')
        if (n) mem().set(new Uint8Array(bytes), p)
        const ok = e.vd_chose(world, id, ticket, bytes ? 1 : 0, q, m, p, n)
        mem().fill(0, p, p + n); step(); return !!ok
      },
      lock() { e.vd_lock(world, id); step() },
      act(node, focus) { e.vd_act(world, id, node, 2); step(); e.vd_act(world, id, node, focus ? 1 : 0); step() },
      /// The screen's name, and what a screen reader is told of it.
      tree() {
        let n = e.vd_tree(world, id, block('tree', 1 << 16), 1 << 16)
        if (n > 1 << 16) { const m = n; n = Math.min(m, e.vd_tree(world, id, block('tree', m), m)) }
        const [screen, ...rest] = dec.decode(new Uint8Array(e.memory.buffer, block('tree', 1), n)).split('\n')
        return { screen, nodes: lines(rest).map(l => { const p = l.split('\t'); return { role: +p[0], flags: +p[1], x: +p[2], y: +p[3], w: +p[4], h: +p[5], id: BigInt(p[6]), name: p[7], value: p[8], text: !p[7] || p[7] === p[8] ? p[8] : p[8] ? p[7] + ' / ' + p[8] : p[7] } }), fields: rest.filter(l => l.startsWith('200\t')).map(l => l.split('\t')).map(p => ({ x: +p[2], y: +p[3], w: +p[4], h: +p[5], id: BigInt(p[6]) })) }
      },
      /// It is taken away: the caller has locked it and let it finish.
      remove() { d.stop(); if (!e.vd_remove(world, id)) throw Error('that device cannot be taken away') },
      stop() { alive = false; clearTimeout(timer); cancelAnimationFrame(raf); pictures.clear(); c.clearRect(0, 0, canvas.width, canvas.height) },
    })
  }
}
