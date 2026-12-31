// How long the app in the page takes with many logins: node web-demo/speed.cjs [module ...]      LOGINS=1000 ROUNDS=3; another module than the page's own, each in turn
// A vault on the laptop and the phone, made here; LOGINS made-up logins by a CSV into the laptop; then locked and opened by both, ROUNDS times.
// Each line: until it is done, and the longest time in which the module answered nothing (it has one thread, so no picture is drawn then and no press is heard).
const fs = require('fs'), http = require('http'), path = require('path'), { chromium } = require('playwright')
const HERE = path.join(__dirname, 'page'), N = +(process.env.LOGINS || 1000), R = +(process.env.ROUNDS || 3)
const TYPES = { '.js': 'text/javascript', '.wasm': 'application/wasm', '.html': 'text/html', '.css': 'text/css', '.json': 'application/json' }, ROLES = [7, 9, 12, 64, 65, 66, 69, 73, 0, 8, 72]
async function one(module) {
  const s = http.createServer((q, r) => { const u = q.url.split('?')[0], f = u === '/demo.wasm' ? module : path.join(HERE, path.normalize(u)); if (!f.startsWith(HERE) && f !== module || !fs.existsSync(f)) { r.statusCode = 404; return r.end() }
    r.setHeader('content-type', TYPES[path.extname(f)] || 'application/octet-stream'); r.end(fs.readFileSync(f)) })
  await new Promise(r => s.listen(0, '127.0.0.1', r))
  const b = await chromium.launch(), p = await (await b.newContext({ viewport: { width: 1440, height: 900 }, reducedMotion: 'reduce' })).newPage()
  await p.goto(`http://127.0.0.1:${s.address().port}/index.html`); await p.waitForFunction(() => window.demo?.ready, null, { timeout: 60000 }); await p.waitForTimeout(500)
  const start = await p.evaluate(() => demoMarks.first), said = d => p.evaluate(d => { const x = demo.all[d].tree(); return x.screen + ' | ' + x.nodes.map(n => n.text).join(' · ') }, d)
  const until = async (d, what, most = 120000) => { for (const end = Date.now() + most; !what.test(await said(d));) { if (Date.now() > end) throw Error(`never ${what} on the ${d}: ${(await said(d)).slice(0, 300)}`); await p.waitForTimeout(10) } }
  const click = async (d, text) => { for (const end = Date.now() + 15000; ; await p.waitForTimeout(60)) {
    const at = () => p.evaluate(([d, text, roles]) => { const x = demo.all[d], n = x.tree().nodes.filter(n => n.text && !(n.flags & 8) && roles.includes(n.role)), m = n.find(q => q.text === text) || n.find(q => q.text.startsWith(text)); if (!m) return null
      const r = x.screen.getBoundingClientRect(), z = r.width / x.width; return [r.x + (m.x + m.w / 2) * z, r.y + (m.y + m.h / 2) * z] }, [d, text, ROLES])
    if (await at()) { await p.waitForTimeout(300); const a = await at(); if (a) { await p.mouse.click(...a); await p.evaluate(() => demo.ask('info')); return } }
    if (Date.now() > end) throw Error(`no "${text}" on the ${d}: ${(await said(d)).slice(0, 300)}`) } }
  const type = async t => { await p.keyboard.type(t); await p.evaluate(() => demo.ask('info')) }
  const got = {}, timed = async (name, begin, end) => {
    await p.evaluate(() => { window.gap = 0; window.on = true; (async () => { while (on) { const t = performance.now(); await demo.ask('info'); gap = Math.max(gap, performance.now() - t); await new Promise(r => setTimeout(r, 4)) } })() })
    const t = Date.now(); await begin(); await end(); const took = Date.now() - t; await p.waitForTimeout(3000); const gap = await p.evaluate(() => { on = false; return gap }); (got[name] ||= []).push([took, Math.round(gap)])
  }
  const hold = async () => { await p.waitForFunction(() => demo.all.laptop.code); await p.waitForSelector('#phone .under button') }
  await click('laptop', 'Add vault'); await click('laptop', 'This computer, a phone'); await click('laptop', 'Continue'); await click('laptop', 'Vault name'); await type('Many'); await click('laptop', 'Vault name again'); await type('Many'); await click('laptop', 'Create vault')
  await hold(); await p.click('#phone .under button'); await p.waitForTimeout(3000)
  await until('phone', /emergency key/)
  for (const d of ['phone', 'laptop']) { await click(d, 'Saved on my other device'); await until(d, /Nothing here yet/) }
  await p.waitForTimeout(9000)
  const csv = 'name,url,username,password\n' + Array.from({ length: N }, (_, i) => `site${i},https://site${i}.example/,ada${i},Made-up-${i}!x`).join('\n') + '\n'
  await click('laptop', 'Add'); await click('laptop', 'Import Passwords'); await p.waitForFunction(() => demo.all.laptop.wants, null, { timeout: 15000 })
  await timed('the CSV looked at', () => p.evaluate(csv => { const d = demo.all.laptop; const k = d.ticket; d.wants = 0; document.querySelector('.chooser')?.remove(); d.chose(k, 'many.csv', new TextEncoder().encode(csv).buffer) }, csv), () => until('laptop', new RegExp(`${N.toLocaleString('en-US')} logins|${N} logins`)))
  await timed('imported', () => click('laptop', 'Import'), async () => { await p.waitForFunction(n => demo.all.laptop.entries >= n, N, { timeout: 120000, polling: 10 }) })
  await p.waitForFunction(n => demo.all.phone.entries >= n, N, { timeout: 120000 }); await p.waitForTimeout(4000); if (/Import|Done/.test(await said('laptop'))) await p.keyboard.press('Escape')
  for (let i = 0; i < R; i++) {
    for (const d of ['laptop', 'phone']) { await click(d, 'Lock'); await until(d, /^locked/) }
    await p.waitForTimeout(1500); await click('laptop', 'Unlock'); if (!(await p.evaluate(() => demo.all.laptop.code))) { await click('laptop', 'Vault name'); await type('Many'); await click('laptop', 'Unlock') }
    await hold(); await timed('opened by both', () => p.click('#phone .under button'), async () => { await p.waitForFunction(n => demo.all.laptop.entries >= n && demo.all.phone.entries >= n, N, { timeout: 120000, polling: 10 }) })
    if (i === 0) { await click('laptop', 'Search').catch(() => {}); await timed('a letter in Search', () => p.keyboard.type('7'), () => until('laptop', /Clear/)); await p.keyboard.press('Escape'); await p.keyboard.press('Escape') }
  }
  console.log(`${path.basename(module)}: ${fs.statSync(module).size} bytes; the page to its first picture ${Math.round(start)} ms; ${N} logins`)
  for (const [k, v] of Object.entries(got)) console.log(`  ${k}: ${v.map(x => x[0]).join(' ')} ms; stood still ${v.map(x => x[1]).join(' ')}`)
  await b.close(); s.close()
}
;(async () => { for (const m of process.argv.length > 2 ? process.argv.slice(2) : [path.join(HERE, 'demo.wasm')]) await one(path.resolve(m)) })().catch(e => { console.error(String(e.stack).slice(0, 900)); process.exit(1) })
