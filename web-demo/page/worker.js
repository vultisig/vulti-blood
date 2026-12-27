// The module lives here, beside the page: whatever it computes, the page goes on. All devices are in one instance, for they share
// its memory and speak to one another in it. A key is hidden in a picture by workers of their own (hiding.js).
import { start } from './machine.js?v=07aa777e'
import { gather, hide } from './hiding.js?v=07aa777e'

const say = (what, more, move) => postMessage({ what, ...more }, move || [])
const devs = {}
let machine = null, module = null, team = null

const STATE = ['flags', 'open', 'entries', 'code', 'vault', 'focus', 'hiding', 'frames', 'ms', 'width', 'height', 'wants', 'ticket']
const pushed = {}
/// What the page has to know of a device, and what a screen reader is told of it when the picture is another.
function push(d) {
  if (devs[d.key] !== d) return
  clearTimeout(d.soon); d.soon = 0
  const s = {}
  for (const k of STATE) s[k] = d[k]
  if (d.frames !== pushed[d.key]) { pushed[d.key] = d.frames; s.tree = d.tree() }
  say('state', { key: d.key, state: s })
}

async function away(d, job) {
  const here = () => devs[d.key] === d
  let made = null, failed = false
  try { made = await hide(job, here) } catch (e) { console.warn('hiding:', e.message); failed = true }
  if (here()) d.hidden(job.no, made?.w || 0, made ? made.h : failed ? 0 : 1, made?.rgba || null)
}

let looks = null
function add(key, name, size, canvas) {
  const d = name ? machine.device(name, canvas, ...size, looks.dark, looks.still) : machine.watch(canvas)
  devs[key] = Object.assign(d, {
    key, soon: 0,
    onclip: (text, ms) => say('clip', { key, text, ms }), ontouch: () => say('touch', { key }), onout: (name, bytes, how) => say('out', { key, name, how, bytes: bytes.buffer }, [bytes.buffer]), onaway: job => away(d, job),
    onstep: () => { d.soon ||= setTimeout(() => push(d), 60) },
  })
}

const DO = {
  /// A second time: what was there is closed, and the module begins anew with a memory of its own.
  async open({ dark, still, few, sizes, canvases }) {
    for (const key in devs) { devs[key].stop(); clearTimeout(devs[key].soon); delete devs[key]; delete pushed[key] }
    machine?.close(); machine = null
    module ||= await WebAssembly.compileStreaming(fetch('demo.wasm?v=07aa777e'))
    machine = await start(module)
    looks = { dark, still }
    for (const [key, name] of [['laptop', 'Laptop'], ['phone', 'Phone'], ['watch', '']]) add(key, name, sizes[key], canvases[key])
    // The helpers come after the first picture, and are all there from then on: nothing is asked of the network later.
    team ||= WebAssembly.compileStreaming(fetch('hide.wasm?v=07aa777e')).then(m => gather(m, few)).catch(e => { console.warn('helpers:', e.message); team = null; return 0 })
  },
  /// One more app beside the others, on the same bus.
  add({ key, name, size, canvas }) { if (devs[key]) throw Error('it is there already'); add(key, name, size, canvas) },
  /// Locked first, and its last jobs done, so that its sessions end as the app ends them.
  async remove({ key }) {
    const d = devs[key]
    d.lock()
    for (let i = 0; i < 40 && d.flags & 16; i++) d.step()
    d.remove(); clearTimeout(d.soon); delete devs[key]; delete pushed[key]
  },
  helpers: () => team,
  info: () => ({ memory: machine.bytes, reached: [...machine.reached], missing: [...machine.missing] }),
  /// For measure.cjs: `all` views made and drawn anew, `n` times; or at each refresh for `ms`; or what is done at rest.
  async bench({ n, ms, rest }) {
    const all = Object.values(devs), out = []
    if (n) { for (let i = 0; i < n; i++) { const t = performance.now(); for (const d of all) d.anew(); out.push(performance.now() - t); if (i % 20 === 19) await new Promise(requestAnimationFrame) } return { out } }
    const frames = all.map(d => d.frames), busy = all.map(d => d.ms), from = performance.now()
    if (rest) await new Promise(r => setTimeout(r, ms))
    else await new Promise(done => { let last = 0; const f = t => { if (last) out.push(t - last); last = t; for (const d of all) d.anew(); performance.now() - from < ms ? requestAnimationFrame(f) : done() }; requestAnimationFrame(f) })
    return { out, frames: all.map((d, i) => d.frames - frames[i]), busy: all.reduce((s, d, i) => s + d.ms - busy[i], 0) / (performance.now() - from) }
  },
}
const CALLS = new Set(['step', 'resize', 'point', 'type', 'scan', 'drop', 'files', 'chose', 'lock', 'act', 'told', 'anew'])

// One after another, in the order they were asked for.
let line = Promise.resolve()
onmessage = e => {
  const { n, to, call, args } = e.data
  line = line.then(async () => {
    try {
      let value
      if (to) { const d = devs[to]; if (!d || !CALLS.has(call)) throw Error('no such call'); value = d[call](...args); push(d) } else value = await DO[call](args)
      say('did', { n, value })
    } catch (x) { say('failed', { n, why: String(x?.message || x), dead: x instanceof WebAssembly.RuntimeError }) }
  })
}
