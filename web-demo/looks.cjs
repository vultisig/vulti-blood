// Whether what is DRAWN has its right size: every text the page puts on a canvas, by the size of its letters and by whether it fits the place the app gave it.
// The other tests read the app's tree, and that is right also where the picture is not.   node looks.cjs [page folder] [folder for pictures]      exit 1 if not
const http = require('http'), fs = require('fs'), path = require('path'), pw = require('playwright')
const HERE = process.argv[2] || path.join(__dirname, 'page'), SHOTS = process.argv[3], T = { '.js': 'text/javascript', '.wasm': 'application/wasm', '.html': 'text/html', '.css': 'text/css', '.json': 'application/json' }
const MARK = '    c.font = font; c.fontKerning ='
/// The app alone: app.html, or index.html where out.py made it that.
const isApp = name => fs.readFileSync(path.join(HERE, name), 'utf8').includes('data-mode="app"')
const server = http.createServer((q, r) => {
  const f = path.join(HERE, q.url.split('?')[0] === '/' ? 'index.html' : q.url.split('?')[0]); if (!fs.existsSync(f)) { r.statusCode = 404; return r.end() }
  let b = fs.readFileSync(f)
  // The page's own drawing, with a note of each text beside it.
  if (f.endsWith('draw.js')) { const t = String(b); if (t.split(MARK).length !== 2) throw Error('draw.js is not as expected'); b = t.replace(MARK, "    if (R.getUint8(p + 47) && !f.text.subarray(at, at + n).includes(10)) { const s = utf8.decode(f.text.subarray(at, at + n)); (globalThis.__drawn ||= new Map()).set(s, [size, widthOf(font, s), w, h, line]) }\n" + MARK) }
  r.setHeader('content-type', T[path.extname(f)] || 'text/plain'); r.end(b)
})
;(async () => {
  await new Promise(y => server.listen(0, '127.0.0.1', y)); const b = await pw.chromium.launch(), base = `http://127.0.0.1:${server.address().port}/`; let bad = 0
  await Promise.all((fs.existsSync(path.join(HERE, 'app.html')) ? ['index.html', 'app.html'] : ['index.html']).map(async name => {
    const p = await b.newPage({ viewport: { width: 1280, height: 860 } }); await p.goto(base + name); await p.waitForFunction(() => window.demo?.ready); await p.waitForTimeout(900)
    const look = async where => {
      const all = []; for (const w of p.workers()) all.push(...await w.evaluate(() => { const l = [...(globalThis.__drawn || [])]; globalThis.__drawn?.clear(); return l }))
      const letters = all.filter(([t]) => /\p{L}{2}/u.test(t)), big = letters.filter(([, [size]]) => size < 7 || size > 40), wide = letters.filter(([, [, need, w, h, line]]) => need > w * 1.12 + 2 && h < line * 1.6)
      const ok = letters.length >= 4 && !big.length && wide.length <= letters.length * 0.05; if (!ok) bad++
      console.log(ok ? 'ok  ' : 'FAIL', `${name}, ${where}: ${letters.length} texts, sizes ${Math.min(...letters.map(x => x[1][0]))} to ${Math.max(...letters.map(x => x[1][0]))}, ${wide.length} wider than their place`, (big.concat(wide)).slice(0, 4).map(x => `${x[0].slice(0, 24)} ${x[1].slice(0, 3).map(v => v.toFixed(0)).join('/')}`).join('; '))
      if (SHOTS) await p.screenshot({ path: path.join(SHOTS, `looks-${name.split('.')[0]}-${where.replace(/\W+/g, '-')}.png`) })
    }
    await look('the first page')
    const act = async n => { await p.waitForFunction(n => demo.all.laptop.tree().nodes.some(m => [7, 8, 9, 12, 65, 66, 69, 72, 73].includes(m.role) && !(m.flags & 8) && m.text.startsWith(n)), n, { timeout: 15000 }); await p.evaluate(async n => { const x = demo.all.laptop, l = x.tree().nodes.filter(m => [7, 8, 9, 12, 65, 66, 69, 72, 73].includes(m.role) && !(m.flags & 8)), m = l.find(m => m.text === n) || l.find(m => m.text.startsWith(n)); await x.act(m.id, [8, 72].includes(m.role)) }, n); await p.waitForTimeout(450) }
    if (isApp(name)) { await act('Add vault'); await look('the setups'); await act('This computer and a picture key'); await act('Continue'); await look('the name'); await p.close(); return }
    for (let k = 0; k < 5; k++) { const w = await p.textContent('#title'); await p.click('#show'); await p.waitForFunction(x => document.getElementById('title').textContent !== x && !document.getElementById('show').disabled, w, { timeout: 30000 }) }
    await look('an open vault with logins'); await act('Settings'); await look('settings'); await p.close()
  }))
  await b.close(); console.log(bad ? `${bad} bad` : 'all fit'); process.exit(bad ? 1 : 0)
})().catch(e => { console.log('FAIL', e.message.slice(0, 500)); process.exit(1) })
