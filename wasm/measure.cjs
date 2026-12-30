// How big and how fast: node web-demo/measure.cjs [wasm]. Headless Chromium on this machine; the server is this machine too.
const fs = require('fs'), http = require('http'), path = require('path'), zlib = require('zlib'), { chromium } = require('playwright')
const HERE = path.join(__dirname, 'page'), WASM = process.argv[2] || path.join(HERE, 'demo.wasm')
const TYPES = { '.js': 'text/javascript', '.wasm': 'application/wasm', '.html': 'text/html', '.css': 'text/css' }
const mid = a => a.sort((x, y) => x - y)[a.length >> 1], at = (a, q) => a.sort((x, y) => x - y)[Math.min(a.length - 1, Math.floor(a.length * q))]
;(async () => {
  const raw = fs.readFileSync(WASM)
  const C = zlib.constants
  console.log('demo.wasm', raw.length, 'gzip -9', zlib.gzipSync(raw, { level: 9 }).length, 'brotli 11', zlib.brotliCompressSync(raw, { params: { [C.BROTLI_PARAM_QUALITY]: 11, [C.BROTLI_PARAM_LGWIN]: 22, [C.BROTLI_PARAM_SIZE_HINT]: raw.length } }).length)
  for (const f of ['index.html', 'demo.css', 'demo.js', 'worker.js', 'hiding.js', 'helper.js', 'machine.js', 'draw.js', 'jobs.js', 'around.js', 'programs.js', 'samples.js', 'words.pack', 'help.json']) { const b = fs.readFileSync(path.join(HERE, f)); console.log(f, b.length, 'gzip', zlib.gzipSync(b, { level: 9 }).length) }
  const s = http.createServer((q, r) => { const f = q.url.startsWith('/demo.wasm') ? WASM : path.join(HERE, path.normalize(q.url.split('?')[0])); if (!fs.existsSync(f)) { r.statusCode = 404; return r.end() }; r.setHeader('content-type', TYPES[path.extname(f)] || 'text/plain'); r.end(fs.readFileSync(f)) })
  await new Promise(r => s.listen(0, '127.0.0.1', r))
  const b = await chromium.launch(), url = `http://127.0.0.1:${s.address().port}/index.html`, first = [], load = []
  let p
  for (let i = 0; i < 5; i++) {
    const c = await b.newContext({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 2, reducedMotion: 'reduce' })
    p = await c.newPage(); await p.goto(url); await p.waitForFunction(() => window.demo?.ready)
    const m = await p.evaluate(() => demoMarks); load.push(m.started); first.push(m.first)
    if (i < 4) await c.close()
  }
  console.log('from the start of the page to the first picture of three devices, ms:', first.map(Math.round).join(' '), '; the module loaded and started after', mid(load) | 0)
  for (let i = 0; i < 5; i++) { const was = await p.textContent('#title'); await p.click('#show'); await p.waitForFunction(x => document.getElementById('title').textContent !== x && !document.getElementById('show').disabled, was, { timeout: 30000 }) }
  const measure = async who => {
    await p.waitForTimeout(4000)
    const r = await p.evaluate(async () => {
      const ask = x => demo.ask('bench', x), all = Object.values(demo.all), three = (await ask({ n: 200 })).out.sort((a, b) => a - b)
      const go = await ask({ ms: 3000 }), gaps = go.out.sort((a, b) => a - b)
      await new Promise(r => setTimeout(r, 1500))
      const rest = await ask({ ms: 5000, rest: true })
      return { three: [three[100], three[190], three[199]], gaps: [1000 * gaps.length / gaps.reduce((s, g) => s + g, 0), gaps[gaps.length >> 1], gaps[gaps.length * .99 | 0]], drawn: go.frames, rest: { drawn: rest.frames, busy: rest.busy }, memory: (await demo.ask('info')).memory }
    })
    console.log(who, 'drawn anew, ms: median', r.three[0].toFixed(1), '95 %', r.three[1].toFixed(1), 'worst', r.three[2].toFixed(1))
    console.log('all anew at each refresh for 3 s: frames a second', r.gaps[0].toFixed(0), 'median gap', r.gaps[1].toFixed(1), '99 %', r.gaps[2].toFixed(1), 'drawn by device', r.drawn.join('/'))
    console.log('at rest, 5 s: frames drawn', r.rest.drawn.join('/'), 'module and drawing busy', (r.rest.busy * 100).toFixed(2) + ' %')
    console.log("the module's memory:", (r.memory / 1048576).toFixed(0), 'MiB')
  }
  await measure('laptop, phone, watch:')
  // The rest of the path: the last step adds the second phone.
  for (let i = 0; i < 5; i++) { const was = await p.textContent('#title'); await p.click('#show'); await p.waitForFunction(x => document.getElementById('title').textContent !== x && !document.getElementById('show').disabled, was, { timeout: 30000 }) }
  if (await p.textContent('#count') !== 'Done') throw Error('the path did not end')
  await measure('laptop, two phones, watch, one vault on three:')
  await b.close(); s.close()
})()
