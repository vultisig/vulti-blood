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
    await at(t, start, 'emergencyformtrue'); await t.click(start, 'Make key'); await t.click(start, 'Coast picture 2'); await t.until(start, 'Save to Files', 118000)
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
    await t.settings(start); await t.click(start, 'Devices and activity'); await t.click(start, 'Add device'); await t.until(start, 'Scan with your other device'); await code(t, start); await t.p.waitForTimeout(500); await holdUp(t.p, o)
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
    async function keys(d, upload) {
      await put(t, d, 'Passphrase', WORDS); await put(t, d, 'Repeat passphrase', WORDS); await t.click(d, 'Make code')
      const a = await keep(t, d, 'Save to Files', /^Emergency code.*\.png$/); await t.click(d, 'Next')
      if (upload) {
        // A picture of the visitor's own, from their disk.
        const png = await p.evaluate(() => { const n = 300, c = document.createElement('canvas'); c.width = c.height = n; const x = c.getContext('2d'), i = x.createImageData(n, n); for (let k = 0; k < n * n * 4; k += 4) { i.data[k] = 120 + 60 * Math.sin(k / 124 % n / 31) + Math.random() * 30; i.data[k + 1] = 110 + 50 * Math.sin(k / 4 / n / 23) + Math.random() * 30; i.data[k + 2] = 130 + Math.random() * 40; i.data[k + 3] = 255 } x.putImageData(i, 0, 0); return c.toDataURL('image/png').split(',')[1] })
        await t.click(d, 'Upload a picture'); await t.click(d, upload); await p.waitForSelector(`#${d} .chooser`)
        const pick = p.waitForEvent('filechooser'); await p.locator(`#${d} .chooser button`, { hasText: 'A file of yours' }).click()
        await (await pick).setFiles({ name: 'mine.png', mimeType: 'image/png', buffer: Buffer.from(png, 'base64') })
      } else await t.click(d, 'Coast picture 2')
      await t.until(d, 'Check both', 118000)
      const b = await keep(t, d, 'Save to Files', /^Picture.*\.png$/); await t.click(d, 'Check both')
      await choose(t, d, 'Choose image', a); await put(t, d, 'Passphrase', WORDS); await t.click(d, 'Check'); await t.until(d, 'Check your picture key', 25000)
      await choose(t, d, 'Choose image', b); await at(t, d, 'seconddevice|keepbackup|unlocked', 40000); check(`on the ${d}: the code and the picture were saved and checked`, true)
      return [a, b]
    }
    await begin(t, start, 'This computer, a picture key', 'Solo'); await at(t, start, 'emergencyformtrue')
    const [a, b] = await keys(start, start === 'phone' ? 'Photos' : ''); await t.shot('shelf')
    let file
    await at(t, start, 'seconddevice'); await t.click(start, 'Not now'); await at(t, start, 'unlocked'); await first(t, start, 'lotus.example')
    // By the code, then by the picture, as on every day.
    for (const [key, name] of [[a, 'code'], [b, 'picture']]) {
      await lock(t, start); await t.click(start, 'Unlock'); await at(t, start, 'keyopen')
      if (name === 'code') { await t.click(start, 'Lost your key'); await at(t, start, 'scanning') }
      await choose(t, start, name === 'code' ? 'Choose image' : 'Choose your key', key); await at(t, start, 'emergencyopen', 40000)
      if (name === 'code') await put(t, start, 'Passphrase', WORDS)
      await put(t, start, 'Vault name', 'Solo'); await t.click(start, 'Open')
      await at(t, start, 'unlocked', 40000); check(`opened with the ${name}`, await t.dev(start, 'entries') === 1)
    }
    // An empty vault is not asked for a backup any more: it is made in Settings, on the laptop by hand, on the phone automatically.
    await t.settings(start); await t.click(start, 'Backup and export')
    if (start === 'laptop') file = await keep(t, start, 'Save encrypted backup', /backup/i)
    else {
      const had = (await shelf(t)).length
      await t.click(start, 'Back up automatically'); await p.waitForFunction(n => document.querySelectorAll('#shelf li').length > n, had, { timeout: 15000 })
      file = (await shelf(t)).find(n => /vulti/i.test(n)); check('automatic backup: written on the shelf', !!file, file)
    }
    // The device is lost: on the other one, from the backup and both keys. The laptop's by its code first, the phone's by its picture.
    const byCode = start === 'laptop'
    await giveTo(t, o, byCode ? a : b); await at(t, o, 'emergencyopen', 40000); if (byCode) await put(t, o, 'Passphrase', WORDS); await put(t, o, 'Vault name', 'Solo'); await t.click(o, 'Open')
    await at(t, o, 'restoreoffer', 25000); await choose(t, o, 'Choose backup', file); await at(t, o, 'checkkey')
    await choose(t, o, 'Choose image', byCode ? b : a); if (!byCode) { await put(t, o, 'Passphrase', WORDS); await t.click(o, 'Check') }
    await at(t, o, 'emergencyformtrue', 40000); await keys(o, '')
    await at(t, o, 'unlocked', 30000); await p.waitForTimeout(3000)
    const wrong = /^unlocked \| Error · ([^·]*)/.exec(await t.dev(o, 'text')); check('the restore ends without an error', !wrong, wrong?.[1])
    if (wrong) await t.click(o, 'OK')
    await t.until(o, 'lotus.example', 20000); check(`restored on the ${o} from the backup, the ${byCode ? 'code and the picture' : 'picture and the code'}, with its login`, true)
    await save(t, o, 'mint.example'); await p.waitForTimeout(2500)
    const kept = !/ \| Error · /.test(await t.dev(o, 'text')); check('a login is saved in the restored vault', kept && await t.dev(o, 'entries') === 2, (await t.dev(o, 'text')).slice(0, 60))
    if (!kept) { await t.click(o, 'OK'); if (await t.spot(o, 'Cancel')) await t.click(o, 'Cancel'); await p.waitForTimeout(500) }
    // And it is on the disk, not in this window alone.
    const again = (await shelf(t)).filter(x => /^Picture/.test(x)).pop()
    await lock(t, o); await t.click(o, 'Unlock'); await at(t, o, 'keyopen'); await choose(t, o, 'Choose your key', again); await at(t, o, 'emergencyopen', 40000); await put(t, o, 'Vault name', 'Solo'); await t.click(o, 'Open')
    await at(t, o, 'unlocked', 40000); await p.waitForTimeout(1500); check('the restored vault opens again with its new picture, and the login of the backup is in it', (await t.dev(o, 'text')).includes('lotus.example'), `${await t.dev(o, 'entries')} entries`)
    await first(t, o, 'nettle.example')
  }
  /// The app's own page (app.html), with no phone at all: one device and its two keys. Saved to the disk, the page loaded again, opened with each key as a file,
  /// a backup, everything deleted, and the vault had back from the backup and the keys.
  const kept = async t => {
    const p = t.p, d = 'laptop', fs = require('fs')
    const down = async (button, name) => { const w = p.waitForEvent('download', { timeout: 30000 }); await t.click(d, button); const g = await w, f = { name: g.suggestedFilename(), mimeType: 'image/png', buffer: fs.readFileSync(await g.path()) }; check(`${button}: ${f.name.replace(/\d{4}.*(?=\.)/, '…')} is downloaded`, name.test(f.name) && f.buffer.length > 500, `${f.buffer.length} bytes`); if (!/\.png$/.test(f.name)) f.mimeType = 'application/octet-stream'; return f }
    const from = async (button, f) => { await t.click(d, button); const w = p.waitForEvent('filechooser'); await p.locator(`#${d} .chooser button`, { hasText: 'A file of yours' }).click(); await (await w).setFiles(f) }
    const keys = async () => {
      await put(t, d, 'Passphrase', WORDS); await put(t, d, 'Repeat passphrase', WORDS); await t.click(d, 'Make code'); const a = await down('Save to Files', /^Emergency code.*\.png$/); await t.click(d, 'Next')
      await t.click(d, 'Coast picture 2'); await t.until(d, 'Check both', 118000); const b = await down('Save to Files', /^Picture.*\.png$/); await t.click(d, 'Check both')
      await from('Choose image', a); await put(t, d, 'Passphrase', WORDS); await t.click(d, 'Check'); await t.until(d, 'Check your picture key', 25000); await from('Choose image', b); await at(t, d, 'seconddevice|keepbackup|unlocked', 40000)
      return [a, b]
    }
    const open = async (f, code) => {
      await t.click(d, 'Unlock'); await at(t, d, 'keyopen'); if (code) { await t.click(d, 'Lost your key'); await at(t, d, 'scanning') }
      await from(code ? 'Choose image' : 'Choose your key', f); await at(t, d, 'emergencyopen', 40000); if (code) await put(t, d, 'Passphrase', WORDS); await put(t, d, 'Vault name', 'Solo'); await t.click(d, 'Open'); await at(t, d, 'unlocked', 40000)
    }
    check('no phone is on the page until it is asked for', !(await p.locator('#phone').isVisible()))
    await begin(t, d, 'This computer, a picture key', 'Solo'); await at(t, d, 'emergencyformtrue'); let [a, b] = await keys()
    await at(t, d, 'seconddevice'); await t.click(d, 'Not now'); await at(t, d, 'unlocked'); await save(t, d, 'lotus.example'); await p.waitForTimeout(1500)
    await t.again(); check('loaded again: the vault is there, locked, with one device', await t.dev(d, 'vault') && !(await t.dev(d, 'open')) && !(await p.locator('#phone').isVisible()))
    await open(b, false); check('the picture key opens it, from a file', await t.dev(d, 'entries') === 1 && (await t.dev(d, 'text')).includes('lotus.example'))
    await save(t, d, 'mint.example'); await p.waitForTimeout(1500); await t.again(); await open(a, true); check('loaded again, the emergency code opens it, with what was added since', await t.dev(d, 'entries') === 2)
    await t.settings(d); await t.click(d, 'Backup and export'); const file = await down('Save encrypted backup', /backup/i)
    await p.click('#restart'); await p.click('#surely'); await p.waitForFunction(() => demo.ready && demo.all.laptop.said.screen && !demo.all.laptop.vault, null, { timeout: 30000 }); check('everything is deleted', true)
    await t.click(d, 'Scan'); await at(t, d, 'scanning'); await from('Choose image', a); await at(t, d, 'emergencyopen', 40000); await put(t, d, 'Passphrase', WORDS); await put(t, d, 'Vault name', 'Solo'); await t.click(d, 'Open'); await at(t, d, 'restoreoffer', 25000)
    // As the page gives it where only known kinds of files are handed out: in a ZIP.
    const zipped = Buffer.from(await p.evaluate(async ([name, b]) => { const { zip } = await import(performance.getEntriesByType('resource').map(e => e.name).find(n => n.includes('/zip.js'))); return Array.from(zip(name, Uint8Array.from(atob(b), c => c.charCodeAt(0)))) }, [file.name, file.buffer.toString('base64')]))
    await from('Choose backup', { name: file.name + '.zip', mimeType: 'application/zip', buffer: zipped }); await at(t, d, 'checkkey'); await from('Choose image', b); await at(t, d, 'emergencyformtrue', 40000); [a, b] = await keys(); await at(t, d, 'unlocked|keepbackup', 30000); await p.waitForTimeout(3000)
    await t.until(d, 'mint.example', 20000); check('had back from the backup and both keys: both logins', await t.dev(d, 'entries') === 2)
    await p.waitForTimeout(1500); await t.again(); await open(b, false); check('and it stays: loaded again, opened with its new picture key', await t.dev(d, 'entries') === 2)
  }
  return { withCode, withPicture, two, three, alone, kept }
}
