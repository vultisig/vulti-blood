// Every way the app has to make a vault, or to come to one, walked by mouse and keys from the first page to a first login.
// Called by test.cjs. `start`: the device it begins on; `other`: the one beside it.
const WORDS = 'three demo words'
module.exports = ({ check, save, holdUp }) => {
  const other = d => d === 'laptop' ? 'phone' : 'laptop'
  const code = (t, d) => t.p.waitForFunction(d => demo.all[d].code, d, { timeout: 20000 })
  const at = (t, d, screen, most = 20000) => t.p.waitForFunction(([d, s]) => new RegExp('^(' + s + ')$').test(demo.all[d].said.screen), [d, screen], { timeout: most }).catch(async () => { throw Error(`never ${screen} on ${d}: ${(await t.dev(d, 'text')).slice(0, 400)}`) })
  const put = async (t, d, field, text) => { await t.click(d, field); await t.type(text) }
  /// Add vault, the set-up, its name twice.
  async function begin(t, d, setup, name) { await t.click(d, 'Add vault'); await t.click(d, setup); await t.click(d, 'Continue'); await put(t, d, 'Vault name', name); await put(t, d, 'Vault name again', name); await t.click(d, 'Create vault') }
  const shelf = t => t.p.evaluate(() => [...document.querySelectorAll('#shelf .what')].map(x => x.firstChild.textContent))
  /// Save to Files: a real download, of the bytes that are on the shelf.
  async function keep(t, d, button, name) {
    const n = (await shelf(t)).length, down = t.p.waitForEvent('download', { timeout: 30000 })
    await t.click(d, button)
    const got = await down, bytes = require('fs').readFileSync(await got.path())
    await t.p.waitForFunction(n => document.querySelectorAll('#shelf li').length > n, n)
    const names = await shelf(t), size = await t.p.evaluate(n => demo.shelf[n].bytes.byteLength, n)
    check(`${button} on the ${d}: downloaded and on the shelf`, got.suggestedFilename() === names[n] && name.test(names[n]) && bytes.length > 500 && bytes.length === size, `${names[n]}, ${bytes.length} bytes`)
    return names[n]
  }
  /// The app's Choose button, and in the panel under the device the thing from the shelf.
  async function choose(t, d, button, name) { await t.click(d, button); const b = t.p.locator(`#${d} .chooser button`, { hasText: name }).first(); await b.waitFor({ timeout: 8000 }); await b.click() }
  /// A button that is there and can't be pressed.
  const off = (t, d, name) => t.p.evaluate(([d, n]) => demo.all[d].said.nodes.some(x => x.text === n && x.flags & 8), [d, name])
  const giveTo = (t, d, name) => t.p.locator('#shelf li', { hasText: name }).first().locator('button', { hasText: d === 'phone' ? /phone$/ : d === 'phone2' ? 'phone 2' : 'laptop' }).click()
  async function lock(t, ...all) { for (const d of all) if (await t.dev(d, 'open')) { await t.click(d, 'Lock'); await at(t, d, 'locked') } await t.p.waitForTimeout(1300) }
  async function first(t, d, site, ...seen) { await save(t, d, site); for (const x of [d, ...seen]) await t.until(x, site, 25000); check(`a first login on the ${d}${seen.length ? ', and it is on ' + seen.join(' and ') : ''}`, true) }

  /// Out of the pages over the list.
  async function leave(t, d) { for (let i = 0; i < 4 && !(await t.spot(d, 'Lock')); i++) { await t.click(d, (await t.spot(d, 'Done')) ? 'Done' : 'Back'); await t.p.waitForTimeout(400) } }

  /// A phone and an emergency key as a QR code, with its passphrase; later it opens the vault with one device.
  const withCode = start => async t => {
    const o = other(start)
    await begin(t, start, 'This computer, a phone', 'Coded'); await code(t, start); await t.p.waitForTimeout(400); await holdUp(t.p, o)
    await at(t, start, 'emergencyformtrue'); await at(t, o, 'emergencyformtrue')
    await t.click(start, 'QR code'); await put(t, start, 'Passphrase', WORDS); await put(t, start, 'Repeat passphrase', WORDS); await t.click(start, 'Make code')
    const key = await keep(t, start, 'Save to Files', /^Emergency code.*\.png$/); await t.p.waitForTimeout(300); await t.shot('saved')
    await t.click(start, 'Check code'); await choose(t, start, 'Choose image', key); await put(t, start, 'Passphrase', WORDS); await t.click(start, 'Check')
    await at(t, start, 'finished|unlocked', 25000); if (await t.dev(start, 'text').then(x => x.startsWith('finished'))) await t.click(start, 'Done')
    check('the saved code was checked', true)
    if (!(await t.dev(o, 'open')) || !(await t.dev(o, 'text')).startsWith('unlocked')) await t.click(o, 'Saved on my other device')
    await at(t, start, 'unlocked'); await at(t, o, 'unlocked'); await first(t, start, 'hazel.example', o)
    await t.settings(start); await t.click(start, 'Backup and export'); const file = await keep(t, start, 'Save encrypted backup', /backup/i); await t.until(start, 'Backup saved as')
    await choose(t, start, 'Restore from backup', file); await t.p.waitForTimeout(2500); const said = (await t.dev(start, 'text')).slice(0, 900); check('a backup is read back into the open vault', /restored|nothing|already|added|0 /i.test(said) && !/not a Vulti backup|failed/i.test(said), said)
    await leave(t, start)
    await lock(t, start, o)
    // On the other device, which did not make it: by a drag from the shelf.
    if (process.env.CHANNEL) await giveTo(t, o, key) // The driver for Firefox starts a drag and never drops, on any page: by the button there.
    else {
      const li = t.p.locator('#shelf li', { hasText: key }).first(), screen = t.p.locator(`#${o} .screen`)
      await li.evaluate(e => scrollBy(0, e.getBoundingClientRect().bottom - innerHeight + 10)); await t.p.waitForTimeout(500)
      const from = await li.locator('.what').boundingBox(), to = await screen.boundingBox()
      await t.p.mouse.move(from.x + 20, from.y + 10); await t.p.mouse.down(); await t.p.mouse.move(from.x + 40, from.y - 20, { steps: 4 }); await t.p.mouse.move(to.x + to.width / 2, to.y + to.height - 40, { steps: 8 }); await t.p.waitForTimeout(100); await t.p.mouse.up()
    }
    await at(t, o, 'emergencyopen'); await put(t, o, 'Passphrase', WORDS); await put(t, o, 'Vault name', 'Coded'); await t.click(o, 'Open')
    await at(t, o, 'unlocked|failed', 25000); check(`the ${o} alone opens it with the emergency code`, await t.dev(o, 'open') && await t.dev(o, 'entries') === 1, (await t.dev(o, 'text')).slice(0, 160))
  }
  /// The same with the key in a picture; it goes to the other device by itself.
  const withPicture = start => async t => {
    const o = other(start)
    await begin(t, start, 'This computer, a phone', 'Pictured'); await code(t, start); await t.p.waitForTimeout(400); await holdUp(t.p, o)
    await at(t, start, 'emergencyformtrue'); await t.click(start, 'Make key'); await t.click(start, 'Coast picture 2'); await t.until(start, 'Save to Files', 240000)
    const key = await keep(t, start, 'Save to Files', /^Picture.*\.png$/); await t.click(start, 'Check key'); await choose(t, start, 'Choose image', key)
    await at(t, start, 'finished', 40000); await t.click(start, 'Done'); check('the saved picture was checked', true)
    await t.p.waitForTimeout(1500); if (!(await t.dev(o, 'text')).startsWith('unlocked')) await t.click(o, 'Done')
    await at(t, start, 'unlocked'); await at(t, o, 'unlocked'); await first(t, start, 'iris.example', o)
    await lock(t, start, o); await giveTo(t, o, key); await at(t, o, 'emergencyopen', 40000); await put(t, o, 'Vault name', 'Pictured'); await t.click(o, 'Open')
    await at(t, o, 'unlocked|failed', 25000); check(`the ${o} alone opens it with the picture`, await t.dev(o, 'open') && await t.dev(o, 'entries') === 1, (await t.dev(o, 'text')).slice(0, 160))
  }
  /// Two devices, and no key.
  const two = start => async t => {
    const o = other(start)
    await begin(t, start, 'This computer, a phone', 'Pair'); await code(t, start); await t.p.waitForTimeout(400); await holdUp(t.p, o)
    for (const d of [o, start]) { await t.click(d, 'Saved on my other device'); await at(t, d, 'unlocked') }
    await first(t, start, 'jade.example', o)
    // A new phone joins the vault that is there.
    await t.p.click('#morephone'); await t.p.waitForFunction(() => demo.all.phone2?.said.screen === 'locked')
    await t.settings(start); await t.click(start, 'Devices and activity'); await t.click(start, 'Add device'); await t.click(start, 'Device. '); await t.until(start, 'Scan with your other device'); await code(t, start); await t.p.waitForTimeout(500); await holdUp(t.p, o)
    await t.until(start, 'Now scan with the new device'); await code(t, start); await t.p.waitForTimeout(500); await holdUp(t.p, 'phone2')
    for (const d of [start, o, 'phone2']) await at(t, d, 'unlocked', 30000)
    check(`Phone 2 joined it from the ${start}, and has the login`, await t.dev('phone2', 'entries') === 1)
    // A name no vault has.
    await lock(t, start, o, 'phone2'); await t.click(start, 'Unlock'); await put(t, start, 'Vault name', 'No such name'); await t.click(start, 'Unlock'); await t.p.waitForTimeout(1500)
    check('a name no vault has: a code as for any other, and nothing is told', (await t.dev(start, 'text')).startsWith('hosting'), (await t.dev(start, 'text')).slice(0, 160))
  }
  /// Three devices, and any two open it.
  const three = start => async t => {
    await t.p.click('#morephone'); await t.p.waitForFunction(() => demo.all.phone2?.said.screen === 'locked')
    const rest = ['laptop', 'phone', 'phone2'].filter(d => d !== start)
    await begin(t, start, 'This computer and two phones', 'Trio')
    await at(t, start, 'setup2'); await code(t, start); await t.p.waitForTimeout(400); await holdUp(t.p, rest[0])
    await at(t, start, 'setup3'); await code(t, start); await t.p.waitForTimeout(400); await holdUp(t.p, rest[1])
    for (const d of [start, ...rest]) await at(t, d, 'unlocked', 30000)
    await first(t, start, 'kelp.example', ...rest)
  }
  /// This device alone: a code for each time, and a spare key in a picture. Then a backup, and all of it brought back on the other device.
  const alone = start => async t => {
    const o = other(start), p = t.p
    /// The code and the picture made, saved and checked: a new vault's, and a restored one's.
    /// The picture that is the vault's only key: saved twice, one copy read back. `Next` is off until then.
    async function key(d, upload) {
      await at(t, d, 'emergencypicture', 40000)
      if (upload) {
        // A picture of the visitor's own, from their disk.
        const png = await p.evaluate(() => { const n = 300, c = document.createElement('canvas'); c.width = c.height = n; const x = c.getContext('2d'), i = x.createImageData(n, n); for (let k = 0; k < n * n * 4; k += 4) { i.data[k] = 120 + 60 * Math.sin(k / 124 % n / 31) + Math.random() * 30; i.data[k + 1] = 110 + 50 * Math.sin(k / 4 / n / 23) + Math.random() * 30; i.data[k + 2] = 130 + Math.random() * 40; i.data[k + 3] = 255 } x.putImageData(i, 0, 0); return c.toDataURL('image/png').split(',')[1] })
        await t.click(d, 'Upload a picture'); await t.click(d, upload); await p.waitForSelector(`#${d} .chooser`)
        const pick = p.waitForEvent('filechooser'); await p.locator(`#${d} .chooser button`, { hasText: 'A file of yours' }).click()
        await (await pick).setFiles({ name: 'mine.png', mimeType: 'image/png', buffer: Buffer.from(png, 'base64') })
      } else await t.click(d, 'Coast picture 2')
      await t.until(d, 'Save to Files', 240000)
      const none = await off(t, d, 'Next'); await keep(t, d, 'Save to Files', /^Picture.*\.png$/)
      const one = await off(t, d, 'Next'), b = await keep(t, d, 'Save a second copy', /^Picture.*\.png$/); at2 = await off(t, d, 'Next'), on = await p.waitForFunction(d => demo.all[d].said.nodes.some(x => x.text === 'Next' && !(x.flags & 8)), d, { timeout: 5000 }).then(() => true, () => false); check(`on the ${d}: Next only after two copies`, none && one && on, `off before: ${none}, after one: ${one}, on after two: ${on}${at2 ? ', a moment later' : ''}`)
      await t.click(d, 'Next'); await at(t, d, 'checkkey'); await choose(t, d, 'Choose image', b); await at(t, d, 'keepbackup', 60000); check(`on the ${d}: the second copy was read back`, true)
      return b
    }
    await begin(t, start, 'This computer and a picture key', 'Solo'); const a = await key(start, start === 'phone' ? 'Photos' : ''); await t.shot('shelf')
    const open = async (d, name) => { await lock(t, d); await t.click(d, 'Unlock'); await at(t, d, 'keyopen'); await choose(t, d, 'Choose your key', name); await at(t, d, 'emergencyopen', 40000); await put(t, d, 'Vault name', 'Solo'); await t.click(d, 'Open') }
    let file
    check('the first backup is not passed by', !(await t.spot(start, 'Not now')) && !!(await t.spot(start, 'Lock')))
    if (start === 'laptop') { await open(start, a); await at(t, start, 'keepbackup', 40000); check('locked and opened again: it is asked for again', true) }
    await keep(t, start, 'Save a backup…', /backup/i)
    if (start === 'phone') { await at(t, start, 'seconddevice', 40000); await t.click(start, 'Not now') }
    await at(t, start, 'unlocked', 40000); await first(t, start, 'lotus.example')
    await open(start, a); await at(t, start, 'unlocked', 40000); check('opened with the picture', await t.dev(start, 'entries') === 1)
    // One with the login in it: in Settings, on the laptop by hand, on the phone automatically.
    await t.settings(start); await t.click(start, 'Backup and export')
    if (start === 'laptop') file = await keep(t, start, 'Save encrypted backup', /backup/i)
    else {
      const had = (await shelf(t)).length
      await t.click(start, 'Back up automatically'); await p.waitForFunction(n => document.querySelectorAll('#shelf li').length > n, had, { timeout: 15000 })
      file = (await shelf(t)).slice(had).find(n => /vulti/i.test(n)); check('automatic backup: written on the shelf', !!file, file)
    }
    // The device is lost: on the other one, from the backup and the picture, and nothing else.
    const last = async name => p.locator('#shelf li', { hasText: name }).last()
    await (await last(a)).locator('button', { hasText: o === 'phone' ? /phone$/ : 'laptop' }).click(); await at(t, o, 'emergencyopen', 40000); await put(t, o, 'Vault name', 'Solo'); await t.click(o, 'Open')
    await at(t, o, 'restoreoffer', 25000); await t.click(o, 'Choose backup'); const row = p.locator(`#${o} .chooser button`, { hasText: file }); await row.first().waitFor({ timeout: 8000 }); await row.last().click()
    const again = await key(o, ''); await keep(t, o, 'Save a backup…', /backup/i)
    await at(t, o, 'unlocked', 40000); await p.waitForTimeout(3000)
    const wrong = /^unlocked \| Error · ([^·]*)/.exec(await t.dev(o, 'text')); check('the restore ends without an error', !wrong, wrong?.[1])
    if (wrong) await t.click(o, 'OK')
    await t.until(o, 'lotus.example', 20000); check(`restored on the ${o} from the backup and the picture alone, with its login`, true)
    await save(t, o, 'mint.example'); await p.waitForTimeout(2500)
    const kept = !/ \| Error · /.test(await t.dev(o, 'text')); check('a login is saved in the restored vault', kept && await t.dev(o, 'entries') === 2, (await t.dev(o, 'text')).slice(0, 60))
    if (!kept) { await t.click(o, 'OK'); if (await t.spot(o, 'Cancel')) await t.click(o, 'Cancel'); await p.waitForTimeout(500) }
    // And it is on the disk, not in this window alone.
    await open(o, again); await at(t, o, 'unlocked', 40000); await p.waitForTimeout(1500); check('the restored vault opens again with its new picture, and the login of the backup is in it', (await t.dev(o, 'text')).includes('lotus.example'), `${await t.dev(o, 'entries')} entries`)
    await first(t, o, 'nettle.example')
  }
  /// The app's own page (app.html), with no phone at all: one device and its two keys. Saved to the disk, the page loaded again, opened with each key as a file,
  /// a backup, everything deleted, and the vault had back from the backup and the keys.
  const kept = async t => {
    const p = t.p, d = 'laptop', fs = require('fs')
    const down = async (button, name) => { const w = p.waitForEvent('download', { timeout: 30000 }); await t.click(d, button); const g = await w, f = { name: g.suggestedFilename(), mimeType: 'image/png', buffer: fs.readFileSync(await g.path()) }; check(`${button}: ${f.name.replace(/\d{4}.*(?=\.)/, '…')} is downloaded`, name.test(f.name) && f.buffer.length > 500, `${f.buffer.length} bytes`); if (!/\.png$/.test(f.name)) f.mimeType = 'application/octet-stream'; return f }
    const from = async (button, f) => { await t.click(d, button); const w = p.waitForEvent('filechooser'); await p.locator(`#${d} .chooser button`, { hasText: 'A file of yours' }).click(); await (await w).setFiles(f) }
    const key = async () => {
      await at(t, d, 'emergencypicture', 40000); await t.click(d, 'Coast picture 2'); await t.until(d, 'Save to Files', 240000); await down('Save to Files', /^Picture.*\.png$/); const b = await down('Save a second copy', /^Picture.*\.png$/)
      await t.click(d, 'Next'); await at(t, d, 'checkkey'); await from('Choose image', b); await at(t, d, 'keepbackup', 60000); return b
    }
    const open = async (f, then = 'unlocked') => { await t.click(d, 'Unlock'); await at(t, d, 'keyopen'); await from('Choose your key', f); await at(t, d, 'emergencyopen', 40000); await put(t, d, 'Vault name', 'Solo'); await t.click(d, 'Open'); await at(t, d, then, 40000) }
    check('no phone is on the page until it is asked for', !(await p.locator('#phone').isVisible()))
    await begin(t, d, 'This computer and a picture key', 'Solo'); let b = await key()
    await p.waitForTimeout(1500); await t.again(); check('loaded again before the first backup: the vault is there, locked, with one device', await t.dev(d, 'vault') && !(await t.dev(d, 'open')) && !(await p.locator('#phone').isVisible()))
    await open(b, 'keepbackup'); check('the picture key opens it, from a file, and the first backup is asked for again', true); await down('Save a backup…', /backup/i); await at(t, d, 'unlocked', 40000)
    await save(t, d, 'lotus.example'); await p.waitForTimeout(1500); await t.again(); await open(b); check('loaded again: the login is there', await t.dev(d, 'entries') === 1 && (await t.dev(d, 'text')).includes('lotus.example'))
    await save(t, d, 'mint.example'); await p.waitForTimeout(1500); await t.settings(d); await t.click(d, 'Backup and export'); const file = await down('Save encrypted backup', /backup/i)
    await p.click('#restart'); await p.click('#surely'); await p.waitForFunction(() => demo.ready && demo.all.laptop.said.screen && !demo.all.laptop.vault, null, { timeout: 30000 }); check('everything is deleted', true)
    await t.click(d, 'Scan'); await at(t, d, 'scanning'); await from('Choose image', b); await at(t, d, 'emergencyopen', 40000); await put(t, d, 'Vault name', 'Solo'); await t.click(d, 'Open'); await at(t, d, 'restoreoffer', 25000)
    // As the page gives it where only known kinds of files are handed out: in a ZIP.
    const zipped = Buffer.from(await p.evaluate(async ([name, b]) => { const { zip } = await import(performance.getEntriesByType('resource').map(e => e.name).find(n => n.includes('/zip.js'))); return Array.from(zip(name, Uint8Array.from(atob(b), c => c.charCodeAt(0)))) }, [file.name, file.buffer.toString('base64')]))
    await from('Choose backup', { name: file.name + '.zip', mimeType: 'application/zip', buffer: zipped }); b = await key(); await down('Save a backup…', /backup/i); await at(t, d, 'unlocked', 40000); await p.waitForTimeout(3000)
    await t.until(d, 'mint.example', 20000); check('had back from the backup and the picture alone: both logins', await t.dev(d, 'entries') === 2)
    await p.waitForTimeout(1500); await t.again(); await open(b); check('and it stays: loaded again, opened with its new picture key', await t.dev(d, 'entries') === 2)
  }
  return { withCode, withPicture, two, three, alone, kept }
}
