// node link.mjs [link.js]: the order in which web-demo/page/link.js turns linking on and off, with a stand-in for the module, the tab lock
// (given and let go 5 ms late) and WebSocket. Asked again before the last answer, the last word counts, and nobody is asked after a no.
import { readFileSync } from 'node:fs'
const file = process.argv[2] ?? new URL('../../../../web-demo/page/link.js', import.meta.url)
const { link } = await import('data:text/javascript;base64,' + readFileSync(file).toString('base64'))
const wait = ms => new Promise(r => setTimeout(r, ms))
let bad = 0, holder = false, refuses = false, opened = 0
const ok = (what, good, more = '') => { if (!good) bad++; console.log(good ? 'ok     ' : 'FAILED ', what, more) }

const locks = {
  async request(_name, _options, then) {
    await wait(5)
    if (refuses) throw new Error('no locks here')
    if (holder) return then(null)
    holder = true
    try { return await then({}) } finally { await wait(5); holder = false }
  },
}
Object.defineProperty(globalThis, 'navigator', { value: { locks }, configurable: true })
globalThis.addEventListener = () => {}
globalThis.WebSocket = class { constructor() { opened++; this.readyState = 0; this.bufferedAmount = 0 } close() { this.readyState = 3 } send() {} }

function page() {
  const memory = new WebAssembly.Memory({ initial: 1 }), said = []
  let ask = 0
  const e = {
    memory,
    vd_link: (_w, _i, _p, len) => { said.push(len ? 'on' : 'off'); ask = len ? 1 : 0; return 1 },
    vd_link_in: () => {},
    vd_link_turn: (_w, _i, _now, p) => { new Uint32Array(memory.buffer, p, 3).set([ask, 0, 60000]) },
    vd_link_act: (_w, _i, p) => { if (!ask) return 0; ask = 0; new Uint32Array(memory.buffer, p, 3).set([1, 1, 4]); return 1 },
  }
  const at = { size: 0, link: 1024, linkout: 8192 }
  return { said, l: link(e, 0, 0, name => at[name], () => {}, () => {}) }
}
const R = ['wss://relay.test/']

let p = page()
let r = await Promise.all([p.l.to(R), p.l.to([])])
ok('on, and off before the lock is there: it ends off', !p.l.on && p.said.at(-1) !== 'on', p.said.join())
ok('  nobody was asked', opened === 0, `${opened} opened`)
ok('  the on says that it did not come to be, the off that it did', r[0] === false && r[1] === true, String(r))
await wait(20)
ok('  the lock is free', !holder)
ok('on', await p.l.to(R) && p.l.on && opened === 1)
r = await Promise.all([p.l.to([]), p.l.to(R)])
ok('off and at once on: it ends on, and says so', r[0] && r[1] && p.l.on && holder && opened === 2, `${r} ${p.said}`)
await Promise.all([p.l.to([]), p.l.to(R), p.l.to([])])
ok('off, on, off: it ends off', !p.l.on && opened === 2, `${p.said} ${opened}`)
await wait(20)
const q = page()
ok('another tab links: refused', await q.l.to(R) && !await p.l.to(R) && !p.l.on)
await q.l.to([])
ok('  it stopped: at once granted', await p.l.to(R) && p.l.on)
await p.l.to([])
ok('  and all let go', !holder)
refuses = true
r = await Promise.race([Promise.all([p.l.to(R), p.l.to([])]), wait(200)])
ok('the browser gives no lock at all: no linking, and the off after it is heard', r?.[0] === false && r[1] && !p.l.on, String(r))
console.log(bad ? `${bad} FAILED` : 'all as expected')
process.exit(bad ? 1 : 0)
