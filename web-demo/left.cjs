// What the module still has of a password: a login is saved in the page, and the module's whole memory is searched for ANY 8 bytes of its password, open, locked, and after a while.
//   NODE_PATH=<where playwright is> node web-demo/left.cjs [folder of the page]       WASM=<another module>; LONG=1: a password of 300 letters in place of 17; PASTE=1: put in at once, not letter by letter
// A module cannot be asked which block is free: once locked nothing of it should be anywhere. Test values only. Ends with 1 if something is left after Lock.
const fs = require('fs'), http = require('http'), path = require('path'), playwright = require('playwright')
const HERE = process.argv[2] || path.join(__dirname, 'page'), TYPES = { '.js': 'text/javascript', '.wasm': 'application/wasm', '.html': 'text/html', '.css': 'text/css', '.json': 'application/json' }
// 15 letters again and again, none of which the page has by itself.
const SECRET = process.env.LONG ? 'kelpQz7#Vorn9wX'.repeat(20) : 'kelpQz7#Vorn9wXke'
const server = http.createServer((q, r) => {
  const n = q.url.split('?')[0].replace(/\/$/, '/index.html'), f = n === '/demo.wasm' && process.env.WASM ? process.env.WASM : path.join(HERE, path.normalize(n))
  if (!fs.existsSync(f)) { r.statusCode = 404; return r.end() }
  let b = fs.readFileSync(f)
  // The module is within the worker: a name for it, for the search alone.
  if (n === '/machine.js') { const a = '  e.__wasm_call_ctors?.()\n', t = b.toString(); if (t.split(a).length !== 2) throw Error('machine.js is not as expected'); b = t.replace(a, a + '  globalThis.looked = e\n') }
  r.setHeader('Content-Type', TYPES[path.extname(f)] || 'application/octet-stream'); r.end(b)
})
;(async () => {
  await new Promise(y => server.listen(0, '127.0.0.1', y))
  const b = await playwright.chromium.launch(), p = await b.newPage()
  await p.goto(`http://127.0.0.1:${server.address().port}/app.html`); await p.waitForFunction(() => window.demo?.ready, null, { timeout: 60000 }); await p.waitForTimeout(1500)
  const act = (d, ...names) => names.reduce((w, n) => w.then(() => p.evaluate(async ([d, n]) => { const end = Date.now() + 15000; for (;;) { const x = demo.all[d], a = x.tree().nodes.filter(m => [7, 8, 9, 12, 65, 66, 69, 72, 73].includes(m.role) && !(m.flags & 8)), m = a.find(m => m.text === n) || a.find(m => m.text.startsWith(n)); if (m) { await x.act(m.id, [8, 72].includes(m.role)); await new Promise(r => setTimeout(r, 400)); return } if (Date.now() > end) throw Error('no ' + n + ': ' + x.tree().nodes.map(q => q.text).join('|').slice(0, 400)); await new Promise(r => setTimeout(r, 80)) } }, [d, n])), Promise.resolve())
  const type = async (d, field, text) => { await act(d, field); await p.evaluate(async ([d, t, one]) => { for (const x of one ? [t] : t) await demo.all[d].type(x); await new Promise(r => setTimeout(r, 250)) }, [d, text, !!process.env.PASTE]) }
  const until = (d, text) => p.waitForFunction(([d, t]) => (demo.all[d].tree().screen + ' | ' + demo.all[d].tree().nodes.map(n => n.text).join(' · ')).includes(t), [d, text], { timeout: 20000 })
  const w = p.workers().find(x => /worker\.js/.test(x.url()))
  const left = () => w.evaluate(s => {
    const m = new Uint8Array(looked.memory.buffer), at = new Set(), by = new Map(); let n = 0
    for (const wide of [1, 2]) for (let i = 0; i < 15; i++) {
      const q = []; for (let k = 0; k < 8; k++) { q.push(s.charCodeAt((i + k) % 15)); if (wide === 2) q.push(0) }
      const key = q[0] | q[1] << 8; by.has(key) ? by.get(key).push(q) : by.set(key, [q])
    }
    for (let i = 0; i + 16 <= m.length; i++) { const all = by.get(m[i] | m[i + 1] << 8); if (all && all.some(q => q.every((c, k) => m[i + k] === c))) { n++; at.add(i >> 5 << 5) } }
    return [n, [...at].slice(0, 6).map(a => a.toString(16) + ' ' + String.fromCharCode(...m.slice(Math.max(0, a - 32), a + 48)).replace(/[^ -~]/g, '.'))]
  }, SECRET.slice(0, 15))
  let bad = 0
  // `most`: undefined, it has to be there, or the search finds nothing at all.
  const say = async (what, most) => { const [n, where] = await left(), ok = most === undefined ? n > 0 : n <= most; bad += !ok; console.log(ok ? 'ok  ' : 'FAIL', what + ': ' + n, ok ? '' : '\n     ' + where.join('\n     ')) }
  try {
    await p.click('#phones'); await act('laptop', 'Add vault', 'This computer, a phone', 'Continue'); await type('laptop', 'Vault name', 'Host'); await type('laptop', 'Vault name again', 'Host'); await act('laptop', 'Create vault')
    await p.waitForFunction(() => demo.all.laptop.code, null, { timeout: 30000 }); await p.click('#phone .under button'); await until('phone', 'emergency key'); await act('phone', 'Saved on my other device'); await until('phone', 'Nothing here yet'); await act('laptop', 'Saved on my other device'); await until('laptop', 'Nothing here yet')
    await say('before', 0)
    await act('laptop', 'Add', 'Login'); await type('laptop', 'Site', 'amber.example'); await type('laptop', 'Username', 'ada'); await type('laptop', 'Password', SECRET); await act('laptop', 'Save'); await p.waitForTimeout(2500)
    await say('saved, both devices open')
    await act('laptop', 'Lock'); await act('phone', 'Lock'); await until('laptop', 'Unlock'); await p.waitForTimeout(2500)
    await say('both locked', 0)
    console.log('    ', await p.textContent('#build').catch(() => ''))
  } catch (e) { bad++; console.log('FAIL', e.message.slice(0, 900)); for (const d of ['laptop', 'phone']) console.log('    ', d, await p.evaluate(d => { const t = demo.all[d]?.tree(); return t && t.screen + ' | ' + t.nodes.map(n => n.text).filter(Boolean).join(' · ').slice(0, 300) }, d)) }
  await b.close(); server.close(); process.exit(bad ? 1 : 0)
})()
