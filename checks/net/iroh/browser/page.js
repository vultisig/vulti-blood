// The wasm app in a browser, driven by lines on the input: node page.js PAGE_FOLDER. An answer for each line: "ok ..." or "no ...". pair.py drives it.
// A folder of `out.py --host` is opened as its visitors have it: link.html, on from the start, loaded again once its service worker holds it.
const { chromium } = require('playwright'), fs = require('fs'), http = require('http'), path = require('path'), rl = require('readline')
const TYPES = { '.js': 'text/javascript', '.wasm': 'application/wasm', '.html': 'text/html', '.css': 'text/css', '.json': 'application/json' }
const RELAYS = ['use1-1', 'usw1-1', 'euc1-1', 'aps1-1'].map(n => `https://${n}.relay.n0.iroh.link./`), PRESSED = [7, 9, 12, 64, 65, 66, 69, 73, 0, 8, 72]
;(async () => {
  const here = path.resolve(process.argv[2]), hosted = fs.existsSync(path.join(here, 'sw.js'))
  const site = http.createServer((q, r) => { const f = path.join(here, q.url.split('?')[0]); fs.readFile(f, (e, b) => { r.writeHead(e ? 404 : 200, { 'content-type': TYPES[path.extname(f)] || 'application/octet-stream' }); r.end(b) }) }).listen(0, '127.0.0.1')
  await new Promise(ok => site.once('listening', ok))
  const by = process.env.HTTPS_PROXY, local = !!process.env.LOCAL
  const b = await chromium.launch({ proxy: by && !local ? { server: by, bypass: '127.0.0.1' } : undefined }), c = await b.newContext({ ignoreHTTPSErrors: local, viewport: { width: 1500, height: 1000 }, deviceScaleFactor: 2 }), p = await c.newPage()
  const asked = [], wrong = []
  c.on('request', r => { if (!/^(blob|data):/.test(r.url())) asked.push(r.url()) })
  p.on('pageerror', e => wrong.push(e.message)); p.on('console', m => { if (m.type() === 'error' || m.type() === 'warning') wrong.push(m.text()) })
  // Playwright does not tell of a worker's WebSockets: the browser's own protocol does.
  const sockets = []
  const text = () => p.evaluate(() => { const t = demo.all.laptop.tree(); return t.screen + ' | ' + t.nodes.map(n => n.text).filter(Boolean).join(' · ') })
  const spot = want => p.evaluate(([want, PRESSED]) => { const x = demo.all.laptop, n = x.tree().nodes.filter(n => n.text && !(n.flags & 8) && PRESSED.includes(n.role)), m = n.find(q => q.text === want) || n.find(q => q.text.startsWith(want)); return m && [m.x + m.w / 2, m.y + m.h / 2, x.height] }, [want, PRESSED])
  const settled = () => p.evaluate(() => demo.ask('info')).then(() => {})
  const until = async (f, ms) => { for (const end = Date.now() + ms; Date.now() < end; await p.waitForTimeout(60)) { const v = await f(); if (v) return v } return null }
  /// The policy that the page's worker came with, and that it came from the service worker.
  const worker = async go => {
    let r = null
    const see = x => { if (/\/worker\.js/.test(x.url())) r = x }
    c.on('response', see); await go(); c.off('response', see)
    return !r ? 'no worker.js was asked for' : !r.fromServiceWorker() ? 'not from the service worker' : r.headers()['content-security-policy'] || 'no policy'
  }
  const DO = {
    async load() {
      const own = `http://127.0.0.1:${site.address().port}/`, open = async name => { await p.goto(own + name); await p.waitForFunction(() => window.demo?.ready, null, { timeout: 60000 }) }
      await open('index.html')
      if (!hosted) return 'ok'
      await p.waitForFunction(() => navigator.serviceWorker.controller, null, { timeout: 60000 })
      // Off: whatever the worker is told, its policy lets it reach nobody.
      const off = await worker(() => open('index.html'))
      if (off.includes('wss:') || !off.includes("connect-src 'self'")) return 'no off: ' + off
      await p.evaluate(u => demo.all.laptop.link(u), RELAYS)
      if (await until(() => p.evaluate(() => demo.all.laptop.linked === 'up'), 4000)) return 'no it reached a relay while off'
      wrong.length = 0
      return 'ok'
    },
    async link(on) {
      if (!hosted) return await p.evaluate(u => demo.all.laptop.link(u), on === 'on' ? RELAYS : []) ? 'ok' : 'no'
      if (on !== 'on') return await p.evaluate(() => demo.all.laptop.link([])) ? 'ok' : 'no'
      const has = await worker(async () => { await p.click('#link'); await p.waitForURL('**/link.html'); await p.waitForFunction(() => window.demo?.ready, null, { timeout: 60000 }) })
      return has.includes('wss://use1-1.relay.n0.iroh.link') ? 'ok' : 'no ' + has
    },
    async linked(want, ms) { return await until(() => p.evaluate(w => demo.all.laptop.linked === w, want), +ms || 10000) ? 'ok' : 'no ' + await p.evaluate(() => demo.all.laptop.linked) },
    async click(want) {
      const s = await until(() => spot(want), 15000)
      if (!s) return 'no ' + await text()
      // Further down in the app's page: the wheel first.
      for (let i = 0; i < 8; i++) { const [x, y, h] = await spot(want) || s; if (y < h - 30 && y > 40) break; await p.evaluate(([y, h]) => demo.all.laptop.step(6, 0, 0, Math.round((y - h / 2) * 16)), [y, h]); await p.waitForTimeout(400) }
      const [x, y] = await spot(want) || s
      await p.evaluate(async ([x, y]) => { const d = demo.all.laptop; await d.point(3, x, y); await d.point(4, x, y); await d.point(5, x, y) }, [x, y])
      await p.waitForTimeout(300); await settled(); return 'ok'
    },
    async type(t) { await p.evaluate(t => demo.all.laptop.type(t), t); return 'ok' },
    async until(want, ms) { return await until(async () => (await text()).includes(want), +ms || 15000) ? 'ok' : 'no ' + await text() },
    async has(want) { return (await text()).includes(want) ? 'ok' : 'no ' + await text() },
    async text() { return 'ok ' + await text() },
    async entries(n, ms) { return await until(() => p.evaluate(n => demo.all.laptop.entries === n, +n), +ms || 20000) ? 'ok' : 'no ' + await p.evaluate(() => demo.all.laptop.entries) },
    async drop(file) { await p.evaluate(b => demo.all.laptop.drop(Uint8Array.from(atob(b), x => x.charCodeAt(0)).buffer), fs.readFileSync(file).toString('base64')); return 'ok' },
    /// The code on its screen, as a picture.
    async code(file) { if (!await until(() => p.evaluate(() => demo.all.laptop.code), 15000)) return 'no ' + await text(); await p.waitForTimeout(500); await p.locator('#laptop canvas').screenshot({ path: file }); return 'ok' },
    async shot(file) { await p.screenshot({ path: file }); return 'ok' },
    async wrong() { return wrong.length ? 'no ' + wrong.join(' / ').slice(0, 600) : 'ok' },
    async asked() { const own = `http://127.0.0.1:${site.address().port}/`, other = [...new Set(asked.filter(u => !u.startsWith(own)))]; return other.length ? 'no ' + other.join(' ') : 'ok' },
  }
  for await (const line of rl.createInterface(process.stdin)) {
    const [call, ...a] = line.split('\t')
    console.log(await DO[call](...a).then(v => String(v).replace(/\n/g, ' '), e => 'no ' + String(e.message).replace(/\n/g, ' ').slice(0, 400)))
  }
  await b.close(); site.close(); process.exit(0)
})()
