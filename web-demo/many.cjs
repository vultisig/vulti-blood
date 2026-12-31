// Many logins: how long the devices stand still while they are imported and opened, and a Cancel and a Lock in the middle of it.
//   node many.cjs FOLDER [N=1000] [MOST=150]      FOLDER: what out.py gives. MOST: the longest turn, ms, that is let pass while it imports or opens
const { serve, app, pw, fs } = require('./few.cjs'), [, , DIR, N = 1000, MOST = 150] = process.argv
// Every message, timer and step of the page's worker is timed; the page itself has no work of the app's.
const TIMED = `;const T=[],wrap=f=>function(...x){const t=performance.now();try{return f.apply(this,x)}finally{const d=performance.now()-t;if(d>20)T.push(Math.round(d))}},st=setTimeout,ra=requestAnimationFrame;self.setTimeout=(f,ms,...x)=>st(typeof f==='function'?wrap(f):f,ms,...x);self.requestAnimationFrame=f=>ra(wrap(f));{const om=onmessage;onmessage=e=>e.data==='turns'?postMessage({what:'turns',t:T.splice(0)}):om(e)}for(const n of ['open','add']){const f=DO[n];DO[n]=async x=>{const r=await f(x);for(const d of Object.values(devs))if(!d.timed){d.timed=1;for(const c of CALLS)if(typeof d[c]==='function')d[c]=wrap(d[c].bind(d))}return r}}`
let good = 0, bad = 0; const check = (w, ok, m = '') => { ok ? good++ : bad++; console.log(ok ? 'ok  ' : 'FAIL', w, String(m).slice(0, 300)) }
;(async () => {
  const s = await serve(DIR, 'index.html', (u, q, r, f) => { if (u !== '/worker.js') return; r.setHeader('content-type', 'text/javascript'); r.end(fs.readFileSync(f, 'utf8') + TIMED); return true })
  const b = await pw.chromium.launch(), p = await b.newPage({ viewport: { width: 1280, height: 860 } }), a = app(p), L = 'laptop'
  await p.addInitScript(() => { const W = Worker; window.Worker = class extends W { constructor(u, o) { super(u, o); if (/worker\.js/.test(u)) { window.theWorker = this; this.addEventListener('message', e => { if (e.data.what === 'turns') window.gotTurns?.(e.data.t) }) } } } })
  const turns = async () => (await p.evaluate(() => new Promise(y => { window.gotTurns = y; theWorker.postMessage('turns') }))).sort((x, y) => y - x)
  const quick = async (w, t0) => { const t = await turns(); check(`${w}: no turn over ${MOST} ms`, !(t[0] > MOST), `${Date.now() - t0} ms in all; the longest ${t.slice(0, 4).join(' ') || 'under 20'}`) }
  const give = async csv => {
    await a.act(L, 'Add', 'Import Passwords'); await p.waitForTimeout(400); const w = p.waitForEvent('filechooser'), mine = p.locator('#laptop .chooser button', { hasText: 'A file of yours' })
    await mine.click({ timeout: 3000 }).catch(async () => { await a.act(L, 'Choose'); await mine.click() }); await (await w).setFiles({ name: 'many.csv', mimeType: 'text/csv', buffer: Buffer.from(csv) }); await a.until(L, 'New · ')
  }
  const csv = (n, of) => 'name,url,username,password\n' + Array.from({ length: n }, (_, k) => `Site ${of}${k},https://${of}${k}.example/,ada${k},Made-up ${k}!xY`).join('\n') + '\n'
  const both = n => p.waitForFunction(n => demo.all.laptop.entries === n && demo.all.phone.entries === n, n, { timeout: 60000 }).then(() => true, () => false), had = async () => `${await a.entries(L)} and ${await a.entries('phone')}`
  const locked = async () => { for (const d of [L, 'phone']) if (await p.evaluate(d => demo.all[d].open, d)) await a.act(d, 'Lock'); await p.waitForFunction(() => !demo.all.laptop.open && !demo.all.phone.open, null, { timeout: 60000 }); await p.waitForTimeout(3000) }
  /// Up to the moment when both begin to open.
  const begin = async () => { await a.act(L, 'Unlock'); if (!await p.evaluate(() => demo.all.laptop.code)) { await a.type(L, 'Vault name', 'Many'); await a.act(L, 'Unlock') } await p.waitForFunction(() => demo.all.laptop.code, null, { timeout: 20000 }); await p.click('#phone .under button') }
  const opened = () => p.waitForFunction(() => demo.all.laptop.open && demo.all.phone.open, null, { timeout: 60000 })
  try {
    await p.goto(s.url); await a.ready(); await a.make('Many'); await p.waitForTimeout(5000); await give(csv(+N, 's')); await turns(); let t0 = Date.now()
    await a.act(L, 'Import'); await a.until(L, 'Imported', 90000); await quick(`${N} logins imported`, t0); check('all are on both devices', await both(+N), await had()); await a.act(L, 'Done').catch(() => {}); await p.waitForTimeout(8000)
    await locked(); await begin(); await turns(); t0 = Date.now(); await opened(); await quick('unlocked', t0); check('all are there', await both(+N), await had())
    // Cancel while it opens.
    await p.waitForTimeout(6000); await locked(); await begin()
    const hit = await p.evaluate(async () => { const x = demo.all.laptop; for (const end = Date.now() + 9000; Date.now() < end;) { const n = x.tree().nodes.find(m => m.text === 'Cancel' && !(m.flags & 8)); if (x.tree().screen === 'working' && !x.open && n) { await x.act(n.id); return 'Cancel on ' + x.tree().screen } if (x.open) return ''; await new Promise(r => setTimeout(r, 5)) } return '' })
    await p.waitForTimeout(6000); check('Cancel while it opens: the laptop stays locked', !!hit && !await p.evaluate(() => demo.all.laptop.open), `${hit || 'it was open first'}; ${(await a.text(L)).slice(0, 60)}`)
    await locked(); await begin(); await opened(); check('and opens the next time, with all', await both(+N), await had())
    // Lock right after Import: what was asked for is saved first, as on a computer.
    await p.waitForTimeout(6000); await give(csv(200, 'late')); await a.act(L, 'Import'); await p.evaluate(async () => { const x = demo.all.laptop; await x.lock() }); await p.waitForFunction(() => !demo.all.laptop.open, null, { timeout: 60000 }); check('Lock in the middle of an import locks', true, (await a.text(L)).slice(0, 60))
    await p.waitForTimeout(1500); await locked(); await p.reload(); await a.ready(); await p.waitForTimeout(500); await begin(); await opened(); check('and nothing of it is lost, also after a reload', await both(+N + 200), await had())
  } catch (e) { check('the whole of it', false, e.message) }
  await b.close(); s.close(); console.log(good, 'ok,', bad, 'bad'); process.exit(bad ? 1 : 0)
})()
