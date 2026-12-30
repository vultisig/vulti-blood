// The app's page on a host of our own (out.py --host): opened once, then without any server; a newer build; whether a browser would install it.
//   node host.cjs <folder of out.py --host> [folder of a newer build]      BROWSER=firefox CHANNEL=moz-firefox BROWSER_PATH=… as in test.cjs
const net = require('net'), http = require('http'), fs = require('fs'), path = require('path'), os = require('os'), playwright = require('playwright')
const [, , FIRST, NEXT] = process.argv, TYPES = { '.js': 'text/javascript', '.wasm': 'application/wasm', '.html': 'text/html', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml', '.png': 'image/png', '.webmanifest': 'application/manifest+json' }
let good = 0, bad = 0, here = FIRST, asked = [], outside = []
const check = (what, ok, more = '') => { ok ? good++ : bad++; console.log(ok ? 'ok  ' : 'FAIL', what, more) }
const handler = (q, r) => { asked.push(q.url); const f = path.join(here, path.normalize(q.url.split('?')[0]).replace(/\/$/, '/index.html')); if (!fs.existsSync(f)) { r.statusCode = 404; return r.end() } r.setHeader('content-type', TYPES[path.extname(f)] || 'text/plain'); r.setHeader('cache-control', 'no-store'); r.end(fs.readFileSync(f)) }
let server, port = 0
const up = () => new Promise(y => { server = http.createServer(handler); server.listen(port, '127.0.0.1', () => { port = server.address().port; y() }) })
const down = () => new Promise(y => { server.closeAllConnections(); server.close(y) })
;(async () => {
  await up()
  // Whatever the browser wants outside of this machine goes to a proxy of this script, which counts it by its name and refuses it: no relay is ever asked.
  // It has to be named to the browser: one that takes the machine's own proxy would reach the real relays.
  const knocks = { relay: 0, other: 0 }, gate = http.createServer((q, r) => { r.statusCode = 502; r.end() })
  gate.on('connect', (q, s) => { s.on('error', () => {}); /\.relay\.n0\.iroh\.link\.?:443$/.test(q.url) ? knocks.relay++ : /^other\.example\.?:443$/.test(q.url) && knocks.other++; s.end('HTTP/1.1 502 no\r\n\r\n') })
  await new Promise(y => gate.listen(0, '127.0.0.1', y))
  const kind = process.env.BROWSER || 'chromium', b = await playwright[kind].launch({ proxy: { server: `http://127.0.0.1:${gate.address().port}`, bypass: '127.0.0.1' }, executablePath: process.env.BROWSER_PATH || undefined, channel: process.env.CHANNEL || undefined }), c = await b.newContext({ viewport: { width: 1280, height: 860 } }), url = `http://127.0.0.1:${port}/`
  console.log(kind, b.version())
  c.on('request', r => { if (!r.url().startsWith(url) && !/^(blob|data):/.test(r.url())) outside.push(r.url()) })
  // Only a worker that Playwright's Firefox froze is loaded again: one that answers, or a page that says why it does not start, is a fault.
  // In the same tab: to close the last one would let a newer build take over.
  const there = async p => {
    for (let i = 0; !await p.waitForFunction(() => window.demo?.ready, null, { timeout: 15000 }).then(() => true, () => false); i++) {
      const state = await p.evaluate(async () => ({ said: document.getElementById('loading')?.textContent, worker: await Promise.race([Promise.resolve().then(() => demo.ask('info')).then(() => 'answers', e => 'fails ' + e.message), new Promise(r => setTimeout(() => r('silent'), 3000))]) }))
      if (!process.env.CHANNEL || i > 3 || state.worker !== 'silent' || state.said !== 'Loading the app…') throw Error('never ready: ' + JSON.stringify(state))
      console.log('     loaded again: the driver froze it'); await p.reload()
    }
    await p.waitForTimeout(1500)
  }
  const wrong = [], open = async () => {
    const p = await c.newPage(); p.on('pageerror', e => wrong.push(e.message)); p.on('console', m => { if (m.type() === 'error') wrong.push(m.text()) })
    await p.goto(url); await there(p); return p
  }
  const act = (p, d, ...names) => names.reduce((w, n) => w.then(() => p.evaluate(async ([d, n]) => { const end = Date.now() + 15000; for (;;) { const x = demo.all[d], a = x.tree().nodes.filter(m => [7, 8, 9, 12, 65, 66, 69, 72, 73].includes(m.role) && !(m.flags & 8)), m = a.find(m => m.text === n) || a.find(m => m.text.startsWith(n)); if (m) { await x.act(m.id, [8, 72].includes(m.role)); await new Promise(r => setTimeout(r, 400)); return } if (Date.now() > end) throw Error('no ' + n + ': ' + x.tree().nodes.map(q => q.text).join('|').slice(0, 300)); await new Promise(r => setTimeout(r, 80)) } }, [d, n])), Promise.resolve())
  const type = async (p, d, field, text) => { await act(p, d, field); await p.evaluate(async ([d, t]) => { await demo.all[d].type(t); await new Promise(r => setTimeout(r, 250)) }, [d, text]) }
  const until = (p, d, text) => p.waitForFunction(([d, t]) => (demo.all[d].tree().screen + ' | ' + demo.all[d].tree().nodes.map(n => n.text).join(' · ')).includes(t), [d, text], { timeout: 20000 })
  const unlock = async p => { await p.waitForTimeout(1300); await act(p, 'laptop', 'Unlock'); if (!await p.evaluate(() => demo.all.laptop.code)) { await type(p, 'laptop', 'Vault name', 'Host'); await act(p, 'laptop', 'Unlock') } await p.waitForFunction(() => demo.all.laptop.code); await p.click('#phone .under button'); await until(p, 'laptop', 'amber.example') }
  const said = (p, text) => p.waitForFunction(t => document.getElementById('offline').textContent === t, text, { timeout: 30000 }).then(() => true, () => false)
  try {
    let p = await open(); check('the page says that it opens without a network', await said(p, 'Opens without a network.'), await p.textContent('#offline'))
    const names = new Set(asked.map(u => u.split('?')[0].slice(1) || 'index.html')), all = fs.readdirSync(here)
    check('asked for: its own files, and each of them', all.every(f => names.has(f)) && [...names].every(f => all.includes(f)), [...names].filter(f => !all.includes(f)).concat(all.filter(f => !names.has(f))).join(' '))
    if (kind === 'chromium') {
      const s = await c.newCDPSession(p), m = await s.send('Page.getAppManifest'), e = await s.send('Page.getInstallabilityErrors')
      // A window without a person's profile ("incognito") may never install: that one is the test's.
      const why = e.installabilityErrors.map(x => x.errorId).filter(x => x !== 'in-incognito'); check('the manifest reads, and nothing keeps Chromium from installing it', !m.errors.length && !why.length, JSON.stringify([m.errors, why]))
    }
    await p.click('#phones'); await act(p, 'laptop', 'Add vault', 'This computer, a phone', 'Continue'); await type(p, 'laptop', 'Vault name', 'Host'); await type(p, 'laptop', 'Vault name again', 'Host'); await act(p, 'laptop', 'Create vault')
    await p.waitForFunction(() => demo.all.laptop.code); await p.click('#phone .under button'); await until(p, 'phone', 'emergency key'); await act(p, 'phone', 'Saved on my other device'); await until(p, 'phone', 'Nothing here yet'); await act(p, 'laptop', 'Saved on my other device'); await until(p, 'laptop', 'Nothing here yet')
    await act(p, 'laptop', 'Add', 'Login'); await type(p, 'laptop', 'Site', 'amber.example'); await type(p, 'laptop', 'Username', 'ada'); await type(p, 'laptop', 'Password', 'Made-up 1!'); await act(p, 'laptop', 'Save'); await until(p, 'phone', 'amber.example'); await p.waitForTimeout(1500)
    await p.close(); await down(); asked = []
    p = await open(); check('the server is gone, the tab was closed: a new one opens it', !asked.length); await unlock(p); check('and the vault opens, with its login', true)
    await p.selectOption('#tongue', 'de'); await until(p, 'laptop', 'Sperren'); check('another language, without a network', true); await p.selectOption('#tongue', 'en')
    if (NEXT) {
      const build = q => q.textContent('#build'), old = await build(p)
      await p.close(); here = NEXT; await up(); asked = []
      p = await open(); check('a newer build on the server: the page that opens is still the old one, whole', await build(p) === old); check('and it says that a newer one is ready', await said(p, 'A newer version is ready: close all its tabs and open it again.'), await p.textContent('#offline'))
      await p.reload(); await there(p); check('loaded again before that: still the old one, and it still says so', await said(p, 'A newer version is ready: close all its tabs and open it again.') && await build(p) === old, await p.textContent('#offline'))
      await unlock(p); await p.close(); await new Promise(r => setTimeout(r, 1500))
      p = await open(); check('closed and opened: the new one', await build(p) !== old, await build(p)); await unlock(p); check('with the vault as it was', true)
      const stores = await p.evaluate(async () => { for (let i = 0; ; i++) { const k = await caches.keys(); if (k.length === 1 || i > 40) return k; await new Promise(r => setTimeout(r, 250)) } }); check('the old build is thrown away', stores.length === 1, stores.join(', '))
      await p.close(); await down(); p = await open(); check('the new one opens without a network as well', await build(p) !== old)
    }
    {
      const RELAYS = ['use1-1', 'usw1-1', 'euc1-1', 'aps1-1'].map(n => `https://${n}.relay.n0.iroh.link./`)
      check('linking is off, and no relay was asked in all of this', !await p.isChecked('#link') && !knocks.relay, `${knocks.relay}`)
      await p.evaluate(u => demo.all.laptop.link(u), RELAYS); await p.waitForTimeout(3000); check('off, not even a page that tries reaches one: the policy stops it', !knocks.relay && await p.evaluate(() => demo.all.laptop.linked) !== 'up', `${knocks.relay} knocks`)
      check('until here nothing but its own host was asked', !outside.length, outside.join(' '))
      await p.click('#link'); await p.waitForURL('**/link.html'); await there(p); await p.waitForTimeout(1500)
      check('turned on: the page says so, and the relays are asked', /^On\./.test(await p.textContent('#linked')) && knocks.relay > 0, `${await p.textContent('#linked')} ${knocks.relay} knocks`)
      const took = await p.evaluate(async () => { await demo.all.laptop.link([]); for (let i = 0; i < 40; i++) { if (await demo.all.laptop.link(['https://other.example./'])) return true; await new Promise(r => setTimeout(r, 100)) } return false }); await p.waitForTimeout(2500); check('on, a host that the page does not name is not reached', took && !knocks.other, `taken: ${took}, ${knocks.other} knocks`)
      check('the vault is there', await p.evaluate(() => demo.all.laptop.vault))
      await p.click('#link'); await p.waitForURL(url); await there(p); const n = knocks.relay; await p.waitForTimeout(3000); check('turned off: nobody is asked any more', knocks.relay === n && !await p.isChecked('#link') && await p.evaluate(() => demo.all.laptop.vault), `${knocks.relay - n}`)
      // What was stopped by the policy is said in the console: that is what this asked for.
      for (let i = wrong.length - 1; i >= 0; i--) if (/relay\.n0\.iroh\.link|other\.example/.test(wrong[i])) wrong.splice(i, 1)
    }
  } catch (e) { check('the whole path', false, e.message.slice(0, 700)) }
  const strange = outside.filter(u => !/^(https|wss):\/\/(use1|usw1|euc1|aps1)-1\.relay\.n0\.iroh\.link\//.test(u)); check('and then the four relays, no other', !strange.length, strange.join(' ')); check('no error', !wrong.length, wrong.join(' / ').slice(0, 600))
  await b.close(); server.close(); gate.close(); console.log(`${good} good, ${bad} bad`); process.exit(bad ? 1 : 0)
})()
