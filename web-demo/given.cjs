// Whether anything of an import is still in the module's memory once both devices are locked: the password, and the user name, which is no secret and shows
// what the wipes do not reach.   node given.cjs FOLDER [N=60]      FOLDER: what out.py gives. Exit 1 if 8 bytes of a password are left
const { serve, app, pw, fs } = require('./few.cjs'), [, , DIR, N = 60] = process.argv, PASS = 'Zq7#kV9!mXw2Lp4$Rt8&yBn3', USER = 'qvarkadabra.markerperson.long'
;(async () => {
  const s = await serve(DIR, 'index.html', (u, q, r, f) => { if (u !== '/machine.js') return; const t = fs.readFileSync(f, 'utf8'), x = t.replace(/^(  e = \(await WebAssembly\.instantiate\(.*\)\)\.exports)$/m, '$1; globalThis.__e = e'); if (t === x) throw Error('machine.js is not as expected'); r.setHeader('content-type', 'text/javascript'); r.end(x); return true })
  const b = await pw.chromium.launch(), p = await b.newPage({ viewport: { width: 1280, height: 860 } }), a = app(p), L = 'laptop'; await p.goto(s.url); await a.ready(); await a.make('Given'); await p.waitForTimeout(4000)
  // From the worker, outside of the module's memory.
  const hits = async text => { let n = 0; for (const w of p.workers()) n += await w.evaluate(pat => { if (!globalThis.__e) return 0; const m = new Uint8Array(__e.memory.buffer); let n = 0; for (let i = 0; i + 8 <= m.length; i++) for (let o = 0; o + 8 <= pat.length; o++) { let k = 0; while (k < 8 && m[i + k] === pat[o + k]) k++; if (k === 8) { n++; i += 7; break } } return n }, [...Buffer.from(text)]); return n }
  await a.act(L, 'Add', 'Import Passwords'); await p.waitForTimeout(400); const w = p.waitForEvent('filechooser'), mine = p.locator('#laptop .chooser button', { hasText: 'A file of yours' }); await mine.click({ timeout: 3000 }).catch(async () => { await a.act(L, 'Choose'); await mine.click() })
  await (await w).setFiles({ name: 'g.csv', mimeType: 'text/csv', buffer: Buffer.from('name,url,username,password\n' + Array.from({ length: +N }, (_, k) => `S${k},https://s${k}.example/,${USER}${k},${PASS}${k}`).join('\n') + '\n') }); await a.until(L, 'New · '); await a.act(L, 'Import'); await a.until(L, 'Imported', 60000)
  const during = [await hits(PASS), await hits(USER)]; await a.act(L, 'Done').catch(() => {}); await p.waitForTimeout(6000); const n = await a.entries('phone')
  for (const d of [L, 'phone']) await a.act(d, 'Lock'); await p.waitForFunction(() => !demo.all.laptop.open && !demo.all.phone.open); await p.waitForTimeout(3000)
  const left = [await hits(PASS), await hits(USER)], ok = during[0] > 0 && n === +N && !left[0]
  console.log(`${n} imported; places with 8 bytes of a password: ${during[0]} open, ${left[0]} locked; of a user name: ${during[1]} open, ${left[1]} locked`); await b.close(); s.close(); process.exit(ok ? 0 : 1)
})().catch(e => { console.log('FAIL', e.message.slice(0, 500)); process.exit(1) })
