// Key pictures made by the page in a browser, each of a vault of its own with a backup; and key pictures made elsewhere, opened here.
// Test vaults only: each folder opens a vault, so it stays on its machine.
//   node keys.cjs make FOLDER_OF_THE_PAGE DIR FROM TO     DIR/<n>/picture.png, backup.vultibackup, name.txt, entries.tsv, what.txt (kind, size, type)
//   node keys.cjs open FOLDER_OF_THE_PAGE DIR             each DIR/<n> with picture.png, backup.vultibackup and name.txt is opened: entries of how many
//   BROWSER=firefox BROWSER_PATH=<Mozilla's own> CHANNEL=moz-firefox      FOLDER_OF_THE_PAGE: what out.py gives
const { serve, app, pw, fs } = require('./few.cjs'), path = require('path'), [, , WHAT, PAGE, DIR, FROM = 0, TO = 29] = process.argv, L = 'laptop'
// The pictures to hide in: the app's own six for every fifth, else drawn here by a fixed seed. Sizes from the least a key fits in to what a camera gives.
const SIZES = [[256, 256], [300, 300], [480, 320], [640, 480], [800, 600], [1024, 768], [1200, 1600], [1920, 1080], [3000, 2000], [4000, 3000]], KINDS = ['photo', 'flat', 'gradient', 'grey', 'stripes', 'dark']
// The drawn ones are counted by themselves, so that every size comes, and every kind as PNG and as JPEG.
const plan = n => { if (n % 5 === 4) return { gallery: n / 5 | 0 }; const m = n - (n / 5 | 0); return { kind: KINDS[m % 6], size: SIZES[m % 10], type: (m / 6 | 0) % 2 ? 'image/jpeg' : 'image/png' } }
const draw = ([kind, [w, h], type, seed]) => {
  const c = document.createElement('canvas'), x = c.getContext('2d'); c.width = w; c.height = h; let s = seed * 7919 + 1; const r = () => (s = (s * 1103515245 + 12345) % 2147483648) / 2147483648
  if (kind === 'flat') { x.fillStyle = '#c9d4e8'; x.fillRect(0, 0, w, h); for (let i = 0; i < 6; i++) { x.fillStyle = `rgb(${r() * 255 | 0},${r() * 255 | 0},${r() * 255 | 0})`; x.fillRect(r() * w, r() * h, r() * w / 2, r() * h / 2) } }
  else if (kind === 'gradient') { const g = x.createLinearGradient(0, 0, w, h); g.addColorStop(0, '#204060'); g.addColorStop(1, '#e0b080'); x.fillStyle = g; x.fillRect(0, 0, w, h) }
  else if (kind === 'stripes') for (let i = 0; i < 40; i++) { x.fillStyle = i % 2 ? '#fff' : '#222'; x.fillRect(0, i * h / 40, w, h / 40 + 1) }
  else {
    // Blots of every size over one another, and the grain of a sensor: what a photo has of shapes and noise.
    x.fillStyle = kind === 'dark' ? '#0c0e12' : '#8a9a78'; x.fillRect(0, 0, w, h)
    for (let i = 0; i < 400; i++) { const q = Math.max(w, h) * (.02 + .25 * r() * r()), v = kind === 'dark' ? 40 : 255, a = [r() * v | 0, r() * v | 0, r() * v | 0]; if (kind === 'grey') a[1] = a[2] = a[0]; const X = r() * w, Y = r() * h, g = x.createRadialGradient(X, Y, 0, X, Y, q); g.addColorStop(0, `rgba(${a},.5)`); g.addColorStop(1, `rgba(${a},0)`); x.fillStyle = g; x.fillRect(X - q, Y - q, 2 * q, 2 * q) }
    const d = x.getImageData(0, 0, w, h), p = d.data; for (let i = 0; i < p.length; i += 4) { const k = (r() - .5) * (kind === 'dark' ? 8 : 18); p[i] += k; p[i + 1] += k; p[i + 2] += k } x.putImageData(d, 0, 0)
  }
  return c.toDataURL(type, .88).split(',')[1]
}
;(async () => {
  const s = await serve(PAGE, 'index.html'), kind = process.env.BROWSER || 'chromium', b = await pw[kind].launch({ executablePath: process.env.BROWSER_PATH || undefined, channel: process.env.CHANNEL || undefined }); let good = 0, bad = 0, no = 0; console.log(kind, b.version())
  const todo = WHAT === 'make' ? Array.from({ length: +TO - +FROM + 1 }, (_, i) => String(+FROM + i).padStart(2, '0')) : fs.readdirSync(DIR).filter(n => fs.existsSync(path.join(DIR, n, 'picture.png'))).sort()
  for (const n of todo) {
    const D = path.join(DIR, n), at = f => path.join(D, f), c = await b.newContext({ viewport: { width: 1280, height: 860 }, acceptDownloads: true, reducedMotion: 'reduce', serviceWorkers: 'block' }), p = await c.newPage(), a = app(p); let what = ''
    const here = (r, ms = 120000) => p.waitForFunction(r => new RegExp('^(' + r + ')$').test(demo.all.laptop.tree().screen), r, { timeout: ms }).catch(async () => { throw Error(`never ${r}: ${(await a.text(L)).slice(0, 300)}`) })
    const down = async (button, f) => { const w = p.waitForEvent('download', { timeout: 60000 }); await a.act(L, button); fs.copyFileSync(await (await w).path(), at(f)) }
    const give = async (button, f) => { if (button) await a.act(L, button); const w = p.waitForEvent('filechooser', { timeout: 20000 }); await p.locator('#laptop .chooser button', { hasText: 'A file of yours' }).click(); await (await w).setFiles(f.buffer ? f : { name: f, mimeType: /png$/.test(f) ? 'image/png' : 'application/octet-stream', buffer: fs.readFileSync(at(f)) }) }
    /// From the page that makes a key to the open vault: two copies, one read back, a first backup.
    const key = async f => { await a.until(L, 'Save to Files', 400000); await down('Save to Files', f); await down('Save a second copy', f); await p.waitForFunction(() => demo.all.laptop.tree().nodes.some(n => n.text === 'Next' && !(n.flags & 8))); await a.act(L, 'Next'); await here('checkkey'); await give('Choose image', f); await here('keepbackup') }
    try {
      await p.goto(s.url); for (let i = 0; process.env.CHANNEL && i < 4 && !await a.ready(12000).then(() => true, () => false); i++) await p.reload(); await a.ready()
      if (WHAT === 'make') {
        const q = plan(+n), name = 'Picture ' + n; fs.mkdirSync(D, { recursive: true }); what = q.kind ? `${q.kind} ${q.size.join('x')} ${q.type.slice(6)}` : `the app's own picture ${q.gallery + 1}`; fs.writeFileSync(at('what.txt'), `${what}; ${kind} ${b.version()}\n`); fs.writeFileSync(at('name.txt'), name + '\n')
        await a.act(L, 'Add vault', 'This computer and a picture key', 'Continue'); await a.type(L, 'Vault name', name); await a.type(L, 'Vault name again', name); await a.act(L, 'Create vault'); await here('emergencypicture')
        if (q.kind) { const data = await p.evaluate(draw, [q.kind, q.size, q.type, +n]); await a.act(L, 'Upload a picture'); await p.waitForTimeout(500); if (!await p.locator('#laptop .chooser').count()) await a.act(L, 'Files').catch(() => a.act(L, 'Choose')); await give('', { name: 'mine.' + q.type.slice(6), mimeType: q.type, buffer: Buffer.from(data, 'base64') }) }
        else { const all = await p.evaluate(() => demo.all.laptop.tree().nodes.filter(n => / picture \d+$/.test(n.text)).map(n => n.text)); await a.act(L, all[q.gallery % all.length]) }
        await Promise.race([a.until(L, 'Save to Files', 400000), p.waitForFunction(() => /too |can't|cannot|another/i.test(demo.all.laptop.tree().nodes.filter(n => n.role === 6 || n.role === 2).map(n => n.text).join(' ')), null, { timeout: 400000 })]).catch(() => {})
        if (!(await a.text(L)).includes('Save to Files')) { fs.writeFileSync(at('refused.txt'), await a.text(L)); fs.rmSync(at('name.txt')); no++; console.log(n, what, '| REFUSED by the app:', (await a.text(L)).slice(0, 260)); continue }
        await key('picture.png'); await down('Save a backup…', 'first.vultibackup'); await here('unlocked|seconddevice'); if ((await a.text(L)).startsWith('seconddevice')) await a.act(L, 'Not now'); await here('unlocked')
        await a.login(`host${n}.example`); await a.until(L, `host${n}.example`); await a.act(L, 'Settings', 'Backup and export'); await down('Save encrypted backup', 'backup.vultibackup'); fs.rmSync(at('first.vultibackup'))
        fs.writeFileSync(at('entries.tsv'), `host${n}.example\tada\tMade-up 1!\t\n`); good++; console.log(n, what, '| made,', fs.statSync(at('picture.png')).size, 'bytes')
      } else {
        what = fs.existsSync(at('what.txt')) ? fs.readFileSync(at('what.txt'), 'utf8').trim() : ''
        await a.act(L, 'Scan'); await here('scanning'); await give('Choose image', 'picture.png'); await here('emergencyopen', 60000); await a.type(L, 'Vault name', fs.readFileSync(at('name.txt'), 'utf8').trim()); await a.act(L, 'Open'); await here('restoreoffer', 30000); await give('Choose backup', 'backup.vultibackup')
        await here('emergencypicture|checkkey', 30000); good++; console.log(n, what, (await a.text(L)).startsWith('checkkey') ? '| its key is read and its backup taken; it wants the other key too' : '| opened: its key is read, and its backup is this vault\'s')
      }
    } catch (e) { bad++; console.log(n, what, '| FAIL', e.message.slice(0, 500)) }
    await c.close()
  }
  await b.close(); s.close(); console.log(good, 'good,', no, 'refused by the app,', bad, 'bad'); process.exit(bad ? 1 : 0)
})()
