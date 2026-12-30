import { given } from './machine.mjs'
import fs from 'fs'
globalThis.addEventListener ||= () => {}
const module = await WebAssembly.compile(fs.readFileSync('demo.wasm')); let e; const draws = []
const im = given(module, () => e), old = im.env.getentropy
im.env.getentropy = (p, n) => { const r = old(p, n); if (watch) draws.push(new Uint8Array(e.memory.buffer, p >>> 0, n >>> 0).slice()); return r }
let watch = false; e = (await WebAssembly.instantiate(module, im)).exports; e.__wasm_call_ctors?.()
const world = e.vd_open(), P = e.blood_alloc(65536, 16) >>> 0, H = e.blood_alloc(16, 16) >>> 0
const put = b => { new Uint8Array(e.memory.buffer).set(b, P); return b.length }, enc = new TextEncoder()
const dev = e.vd_add(world, P, put(enc.encode('One')), 800, 600, 0, 0, 0); console.log('device', dev)
const sp = e.__stack_pointer?.value
const crypto2 = (await import('crypto')).createHash
const forms = b => { const h = crypto2('sha512').update(b).digest(), a = Buffer.from(h.subarray(0, 32)); a[0] &= 248; a[31] = a[31] & 127 | 64
  return { 'the key': Buffer.from(b), 'its base64': Buffer.from(Buffer.from(b).toString('base64')).subarray(0, 40), 'its scalar': a, 'its prefix': h.subarray(32) } }
const look = (what) => { const m = Buffer.from(e.memory.buffer), out = []
  draws.forEach((b, i) => { if (b.length !== 32) return; for (const [k, w] of Object.entries(forms(b))) { const at = []; for (let x = m.indexOf(w); x >= 0; x = m.indexOf(w, x + 1)) at.push(x); if (at.length) out.push(`draw ${i} ${k}: ${at.length} at ${at.map(x => x.toString(16)).join(' ')}`) } })
  console.log(what + ': ' + (out.join('; ') || 'nothing') ); return out }
let t = 1000; const turn = () => { e.vd_link_turn(world, dev, t += 10, H, 3); const acts = new Uint32Array(e.memory.buffer, H, 3)[0], open = []; for (let i = 0; i < acts; i++) { e.vd_link_act(world, dev, H, 3, P, 65536); const [k, n, l] = new Uint32Array(e.memory.buffer, H, 3); open.push([k, n, l]) } return open }
const relays = ['use1', 'usw1', 'euc1', 'aps1'].map(x => `https://${x}-1.relay.n0.iroh.link./`).join('\n')
const rounds = +(process.argv[2] || 1)
for (let r = 0; r < rounds; r++) {
  watch = true; draws.length = 0
  console.log('on:', e.vd_link(world, dev, P, put(enc.encode(relays)), t), 'draws', draws.map(d => d.length).join(',')); look('just on')
  const a = turn(), ns = a.filter(x => x[0] === 1).map(x => x[1]); console.log('opens', ns.length)
  for (const n of ns) e.vd_link_in(world, dev, n, 0, 0, P, put(enc.encode('iroh-relay-v2')), t); look('sockets open')
  const ch = new Uint8Array(17); globalThis.crypto.getRandomValues(ch); ch[0] = 0
  for (const n of ns) e.vd_link_in(world, dev, n, 1, 0, P, put(ch), t); console.log('answers', JSON.stringify(turn())); look('signed')
  for (const n of ns) e.vd_link_in(world, dev, n, 1, 0, P, put(new Uint8Array([2])), t); console.log('after', JSON.stringify(turn())); look('in')
  if (e.vd_look_dial) {
    const id = [...Buffer.from('3d4017c3e843895a92b70aa74d1b7ebc9c982ccf2ec4968cc0cd55f12af4660c', 'hex')].map(x => x.toString(16).padStart(2, '0')).join('')
    console.log('dial:', e.vd_look_dial(world, dev, P, put(enc.encode('vn' + id + ',https://use1-1.relay.n0.iroh.link./')))); console.log('sent', JSON.stringify(turn())); look('dialling')
    for (let i = 0; i < 40; i++) { t += 1000; turn() } look('nobody answered')
  }
  console.log('off:', e.vd_link(world, dev, P, 0, t)); turn(); look('off'); watch = false
}
e.vd_close(world); look('closed')
