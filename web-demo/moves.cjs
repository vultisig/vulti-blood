// A vault as files, between the wasm app and another version. Test vaults only: a code, its passphrase and a picture key together open the vault, so the folder stays on its machine.
//   node moves.cjs make FOLDER_OF_THE_PAGE DIR             a vault made here: DIR/backup.vultibackup, code.png, passphrase.txt, name.txt, entries.tsv
//   node moves.cjs open FOLDER_OF_THE_PAGE DIR [picture]   opens DIR's backup by code.png and passphrase.txt, or by picture.png, and writes DIR/shown.csv: the app's own export, name,url,username,password,note
// FOLDER_OF_THE_PAGE: what out.py gives. A line of the .tsv: host, username, password, notes, with \t, \n and \\ written so.
const { serve, app, pw, fs } = require('./few.cjs'), path = require('path'), [, , WHAT, PAGE, DIR, HOW] = process.argv
const at = n => path.join(DIR, n), read = n => fs.readFileSync(at(n), 'utf8').replace(/\n$/, ''), line = x => x.map(v => v.replace(/[\\\t\n]/g, c => ({ '\\': '\\\\', '\t': '\\t', '\n': '\\n' })[c])).join('\t')
const file = n => ({ name: n, mimeType: /png$/.test(n) ? 'image/png' : 'application/octet-stream', buffer: fs.readFileSync(at(n)) })
;(async () => {
  const s = await serve(PAGE, 'index.html'), b = await pw.chromium.launch(), c = await b.newContext({ viewport: { width: 1280, height: 860 }, acceptDownloads: true, reducedMotion: 'reduce', serviceWorkers: 'block' }), p = await c.newPage(), a = app(p), L = 'laptop'
  const here = r => p.waitForFunction(r => new RegExp('^(' + r + ')$').test(demo.all.laptop.tree().screen), r, { timeout: 90000 }).catch(async () => { throw Error(`never ${r}: ${(await a.text(L)).slice(0, 500)}`) })
  const down = async (button, n) => { const w = p.waitForEvent('download', { timeout: 60000 }); await a.act(L, button); fs.copyFileSync(await (await w).path(), at(n)) }
  const give = async (button, n) => { await a.act(L, button); const w = p.waitForEvent('filechooser'); await p.locator('#laptop .chooser button', { hasText: 'A file of yours' }).click(); await (await w).setFiles(file(n)) }
  let bad = 0
  try {
    await p.goto(s.url); await a.ready()
    if (WHAT === 'make') {
      fs.mkdirSync(DIR, { recursive: true })
      const name = 'Moved', pass = 'three demo words', made = [['amber.example', 'ada', 'Made-up 1!', ''], ['birch.example', 'bo@birch.example', 'pä ß "quoted", 東京', 'two\nlines'], ['cedar.example', '', 'x', 'a note'], ['dune.example', 'dee', ' leading and trailing ', '']]
      await p.click('#phones'); await a.act(L, 'Add vault', 'This computer, a phone', 'Continue'); await a.type(L, 'Vault name', name); await a.type(L, 'Vault name again', name); await a.act(L, 'Create vault')
      await p.waitForFunction(() => demo.all.laptop.code); await p.click('#phone .under button'); await here('emergencyformtrue')
      await a.act(L, 'QR code'); await a.type(L, 'Passphrase', pass); await a.type(L, 'Repeat passphrase', pass); await a.act(L, 'Make code'); await down('Save to Files', 'code.png')
      await a.act(L, 'Check code'); await give('Choose image', 'code.png'); await a.type(L, 'Passphrase', pass); await a.act(L, 'Check'); await here('finished|unlocked'); if ((await a.text(L)).startsWith('finished')) await a.act(L, 'Done')
      await here('unlocked')
      for (const [h, u, w, n] of made) { await a.act(L, 'Add', 'Login'); await a.type(L, 'Site', h); if (u) await a.type(L, 'Username', u); await a.type(L, 'Password', w); if (n) await a.type(L, 'Notes', n); await a.act(L, 'Save'); await a.until(L, h) }
      await a.act(L, 'Settings', 'Backup and export'); await down('Save encrypted backup', 'backup.vultibackup')
      fs.writeFileSync(at('name.txt'), name + '\n'); fs.writeFileSync(at('passphrase.txt'), pass + '\n'); fs.writeFileSync(at('entries.tsv'), made.map(line).join('\n') + '\n'); console.log('made', made.length, 'logins')
    } else {
      await p.waitForTimeout(500); await a.act(L, 'Scan'); await here('scanning'); await give('Choose image', HOW === 'picture' ? 'picture.png' : 'code.png'); await here('emergencyopen')
      if (HOW !== 'picture') await a.type(L, 'Passphrase', read('passphrase.txt'))
      await a.type(L, 'Vault name', read('name.txt')); await a.act(L, 'Open'); await here('restoreoffer'); await give('Choose backup', 'backup.vultibackup')
      // A vault on one device of the released app has both keys, and needs both here: the other one now.
      await here('emergencypicture|checkkey')
      if ((await a.text(L)).startsWith('checkkey')) { await give('Choose image', HOW === 'picture' ? 'code.png' : 'picture.png'); await here('emergencypicture|checkkeytrue|checkkey'); if (HOW === 'picture') { await a.type(L, 'Passphrase', read('passphrase.txt')); await a.act(L, 'Check') } }
      // A restored vault gets a key of its own: a picture of the app's, saved twice, one read back, and a first backup.
      await here('emergencypicture'); await a.act(L, 'Coast picture 2'); await a.until(L, 'Save to Files', 240000); await down('Save to Files', 'new-1.png'); await down('Save a second copy', 'new-2.png')
      await p.waitForFunction(() => demo.all.laptop.tree().nodes.some(n => n.text === 'Next' && !(n.flags & 8))); await a.act(L, 'Next'); await here('checkkey'); await give('Choose image', 'new-2.png'); await here('keepbackup'); await down('Save a backup…', 'new.vultibackup'); await here('unlocked|seconddevice')
      if ((await a.text(L)).startsWith('seconddevice')) await a.act(L, 'Not now')
      await here('unlocked'); await p.waitForTimeout(3000); console.log('entries', await a.entries(L))
      await a.act(L, 'Settings', 'Backup and export', 'Export passwords as CSV'); await p.waitForTimeout(600); console.log((await a.text(L)).slice(0, 400)); await down('Export', 'shown.csv'); console.log('shown.csv written')
    }
  } catch (e) { bad = 1; console.log('FAIL', e.message.slice(0, 900)) }
  await b.close(); s.close(); process.exit(bad)
})()
