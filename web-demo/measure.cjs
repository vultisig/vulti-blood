// How big and how fast: node web-demo/measure.cjs [wasm]. Headless Chromium on this machine; the server is this machine too.
const fs = require('fs'), http = require('http'), path = require('path'), zlib = require('zlib'), { chromium } = require('playwright')
const HERE = path.join(__dirname, 'page'), WASM = process.argv[2] || path.join(HERE, 'demo.wasm')
const TYPES = { '.js': 'text/javascript', '.wasm': 'application/wasm', '.html': 'text/html', '.css': 'text/css' }
const mid = a => a.sort((x, y) => x - y)[a.length >> 1], at = (a, q) => a.sort((x, y) => x - y)[Math.min(a.length - 1, Math.floor(a.length * q))]
;(async () => {
  const raw = fs.readFileSync(WASM)
  const C = zlib.constants
  console.log('demo.wasm', raw.length, 'gzip -9', zlib.gzipSync(raw, { level: 9 }).length, 'brotli 11', zlib.brotliCompressSync(raw, { params: { [C.BROTLI_PARAM_QUALITY]: 11, [C.BROTLI_PARAM_LGWIN]: 22, [C.BROTLI_PARAM_SIZE_HINT]: raw.length } }).length)
  for (const f of ['index.html', 'demo.css', 'demo.js', 'machine.js', 'draw.js']) { const b = fs.readFileSync(path.join(HERE, f)); console.log(f, b.length, 'gzip', zlib.gzipSync(b, { level: 9 }).length) }
  const s = http.createServer((q, r) => { const f = q.url === '/demo.wasm' ? WASM : path.join(HERE, path.normalize(q.url)); if (!fs.existsSync(f)) { r.statusCode = 404; return r.end() }; r.setHeader('content-type', TYPES[path.extname(f)] || 'text/plain'); r.end(fs.readFileSync(f)) })
  await new Promise(r => s.listen(0, '127.0.0.1', r))
  const b = await chromium.launch(), url = `http://127.0.0.1:${s.address().port}/index.html`, first = [], load = [], compile = []
  let p
  for (let i = 0; i < 5; i++) {
    const c = await b.newContext({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 2, reducedMotion: 'reduce' })
    p = await c.newPage(); await p.goto(url); await p.waitForFunction(() => window.demoMarks?.first)
    const m = await p.evaluate(() => demoMarks); load.push(m.loaded - m.begun); compile.push(m.compiled - m.loaded); first.push(m.first)
    if (i < 4) await c.close()
  }
  console.log('from the start of the page to the first picture of three devices, ms:', first.map(Math.round).join(' '), '; of it loading', mid(load) | 0, 'compiling and starting', mid(compile) | 0)
  for (let i = 0; i < 5; i++) { const was = await p.textContent('#title'); await p.click('#show'); await p.waitForFunction(x => document.getElementById('title').textContent !== x && !document.getElementById('show').disabled, was, { timeout: 30000 }) }
  await p.waitForTimeout(4000)
  const r = await p.evaluate(async () => {
    const { laptop, phone, watch } = demo.all, all = [laptop, phone, watch], out = {}
    // Each device's view made, laid out and drawn whole, though nothing changed: what a frame costs at the most.
    const step = [], n = 200
    for (const d of all) d.anew()
    for (let i = 0; i < n; i++) { const t = performance.now(); for (const d of all) d.anew(); step.push(performance.now() - t); if (i % 20 === 19) await new Promise(requestAnimationFrame) }
    step.sort((a, b) => a - b); out.three = [step[n >> 1], step[n * .95 | 0], step[n - 1]]
    const gaps = [], frames0 = all.map(d => d.frames); let last = 0
    await new Promise(done => { const from = performance.now(); const f = t => { if (last) gaps.push(t - last); last = t; for (const d of all) d.anew(); t - from < 3000 ? requestAnimationFrame(f) : done() }; requestAnimationFrame(f) })
    let frames
    gaps.sort((a, b) => a - b); out.gaps = [1000 * gaps.length / gaps.reduce((s, g) => s + g, 0), gaps[gaps.length >> 1], gaps[gaps.length * .99 | 0]]; out.drawn = all.map((d, i) => d.frames - frames0[i])
    // At rest: how often anything is drawn, and how much of the time the module works.
    await new Promise(r => setTimeout(r, 1500))
    const ms = all.map(d => d.ms); frames = all.map(d => d.frames); const t0 = performance.now()
    await new Promise(r => setTimeout(r, 5000))
    out.rest = { drawn: all.map((d, i) => d.frames - frames[i]), busy: all.reduce((s, d, i) => s + d.ms - ms[i], 0) / (performance.now() - t0) }
    out.memory = demo.machine.bytes
    return out
  })
  console.log('three devices drawn anew, ms: median', r.three[0].toFixed(1), '95 %', r.three[1].toFixed(1), 'worst', r.three[2].toFixed(1))
  console.log('all three anew at each refresh for 3 s: frames a second', r.gaps[0].toFixed(0), 'median gap', r.gaps[1].toFixed(1), '99 %', r.gaps[2].toFixed(1), 'drawn by device', r.drawn.join('/'))
  console.log('at rest, 5 s: frames drawn', r.rest.drawn.join('/'), 'module and drawing busy', (r.rest.busy * 100).toFixed(2) + ' %')
  console.log("the module's memory:", (r.memory / 1048576).toFixed(0), 'MiB')
  await b.close(); s.close()
})()
