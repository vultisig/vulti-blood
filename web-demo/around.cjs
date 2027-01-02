// What a computer has around the app's window (page/around.js, page/programs.js, blood/web), and the app's features one after another: walks of test.cjs,
// each by a mouse and a keyboard. `TALK=1`: what the screens said, too.
module.exports = ({ check, save, holdUp, APP }) => {
  /// A vault on laptop and phone, open on both.
  async function vault(t, name = 'Around') {
    const { p, click, type, until } = t
    await click('laptop', 'Add vault'); await click('laptop', 'This computer, a phone'); await click('laptop', 'Continue'); await click('laptop', 'Vault name'); await type(name); await click('laptop', 'Vault name again'); await type(name); await click('laptop', 'Create vault')
    await p.waitForFunction(() => demo.all.laptop.code); await holdUp(p, 'phone'); await until('phone', 'emergency key')
    for (const d of ['phone', 'laptop']) { await click(d, 'Saved on my other device'); await until(d, 'Nothing here yet') }
  }
  /// The laptop alone is locked, and opened with the phone.
  async function unlock(t, name = 'Around') {
    const { p, click, type, until, dev } = t
    if (await dev('phone', 'open')) { await p.evaluate(() => demo.all.phone.lock()); await until('phone', 'locked | ') }
    await p.waitForTimeout(1300); await click('laptop', 'Unlock'); if (!(await dev('laptop', 'code'))) { await click('laptop', 'Vault name'); await type(name); await click('laptop', 'Unlock') }
    await p.waitForFunction(() => demo.all.laptop.code); await holdUp(p, 'phone'); await until('laptop', 'unlocked | ')
  }
  const right = async (t, d, text) => { let s; for (let i = 0; i < 60 && !(s = await t.spot(d, text)); i++) await t.p.waitForTimeout(100); await t.p.waitForTimeout(200); s = await t.spot(d, text) || s; await t.p.mouse.click(s[0], s[1], { button: 'right' }); await t.p.waitForSelector(`#${d} .rowmenu`) }
  const lines = p => p.locator('.rowmenu > button').allTextContents()
  const play = async (t, name) => { if (!await t.p.evaluate(() => document.getElementById('around').open)) await t.p.click('#around summary'); await t.p.click(`#around li button:text-is("${name}")`) }
  /// `go`: presses, one after another; `put`: a field and its text; `sees`: waits for it on a device's screen, and counts as a check; `tab`: a program of the page.
  const more = t => {
    const { p, click, type, dev } = t
    const out = {
      go: async (d, ...names) => { for (const n of names) { await click(d, n); await p.waitForTimeout(n === 'Settings' ? 900 : 350) } },
      /// As a screen reader presses it: a part further down is brought into view first.
      act: async (d, ...names) => { for (const n of names) { const end = Date.now() + 12000; for (;;) { if (await p.evaluate(async ([d, n]) => { const x = demo.all[d], all = x.tree().nodes.filter(m => [7, 9, 12, 64, 65, 66, 69, 73].includes(m.role) && !(m.flags & 8)), m = all.find(m => m.text === n) || all.find(m => m.text.startsWith(n)); if (m) await x.act(m.id, false); return !!m }, [d, n])) break; if (Date.now() > end) throw Error(`no "${n}" on the ${d}: ${await dev(d, 'text')}`); await p.waitForTimeout(100) } await p.waitForTimeout(500) } },
      put: async (d, field, text) => { await click(d, field); await type(text) },
      sees: async (what, d, re, most = 12000) => { const end = Date.now() + most; let s = ''; while (!re.test(s = await dev(d, 'text')) && Date.now() < end) await p.waitForTimeout(80); check(what, re.test(s), re.test(s) ? '' : s.slice(0, 900)); if (process.env.TALK) console.log('     ', d, s.slice(0, 1100)) },
      talk: async (d = 'laptop') => { if (process.env.TALK) console.log('     ', d, (await dev(d, 'text')).slice(0, 1400)) },
      tab: async n => { if (!await p.evaluate(() => document.getElementById('programs').open)) { await p.click('#programs summary'); await p.waitForTimeout(400) } await p.click(`#programs nav button:text-is("${n}")`); await p.waitForTimeout(900) },
      esc: async () => { await p.keyboard.press('Escape'); await p.waitForTimeout(400) },
      example: async n => { await p.click(`.chooser button:text-is("An example: ${n}")`); await p.waitForTimeout(600) },
      /// Until `f` gives something that `re` takes.
      wait: async (what, f, re, most = 15000) => { const end = Date.now() + most; let s = ''; while (!re.test(s = await f()) && Date.now() < end) await p.waitForTimeout(100); check(what, re.test(s), re.test(s) ? '' : String(s).slice(-700)) },
    }
    return out
  }
  const said = p => () => p.textContent('.website .said'), log = p => () => p.textContent('#programs .log')

  return {
    /// It sleeps, the screen locks, nobody is there, the window closes, the app ends.
    async system(t) {
      const { until, dev } = t
      await vault(t); await save(t, 'laptop', 'cedar.example'); await until('laptop', 'cedar.example')
      for (const name of ['Sleep', '15 minutes pass', 'Lock screen', 'Other account']) { await play(t, name); await until('laptop', 'locked | '); check(`${name}: the vault locks`, !(await dev('laptop', 'open'))); await unlock(t) }
    },
    async closes(t) {
      const { p, until, dev, shot } = t
      await vault(t); await save(t, 'laptop', 'cedar.example'); await until('laptop', 'cedar.example')
      await play(t, 'Close window'); await p.waitForSelector('#laptop .cover'); await shot('closed'); check('the window closes, and the vault with it', !(await dev('laptop', 'open'))); check('the phone, which nobody told anything, stays as it was', await dev('phone', 'open'))
      await p.click('#laptop .cover button'); await until('laptop', 'locked | '); check('opened again, it knows its vault', await dev('laptop', 'vault')); await unlock(t); check('with what was saved', await dev('laptop', 'entries') === 1)
      // A restart used to subtract another footer from the window each time.
      const count = 3
      for (let i = 1; i <= count; i++) {
        await play(t, 'Quit')
        await p.click('#laptop .cover button')
        await p.waitForSelector('#laptop .cover', { state: 'detached' })
        await until('laptop', 'locked | ')
        {
          await until('laptop', 'Unlock')
          const bounds = await p.evaluate(() => {
            const d = demo.all.laptop, nodes = d.tree().nodes
            const unlock = nodes.find(n => n.text === 'Unlock')
            const footer = nodes.find(n => n.text === 'software key')
            return { height: d.height, bottom: unlock && unlock.y + unlock.h, footer: footer?.y, end: footer && footer.y + footer.h }
          })
          check(`Unlock stays above the footer after restart ${i}`,
            bounds.bottom <= bounds.footer && Math.abs(bounds.end - bounds.height) <= 2, JSON.stringify(bounds))
        }
      }
      await unlock(t); check('after Quit too', await dev('laptop', 'entries') === 1)
    },
    /// A row's menu by the right button and by the keyboard; the decoy.
    async rows(t) {
      const { p, until, shot } = t, { go, put, sees } = more(t)
      await vault(t); await save(t, 'laptop', 'cedar.example'); await until('laptop', 'cedar.example'); await p.waitForTimeout(400)
      {
        const row = await p.evaluate(async () => {
          const d = demo.all.laptop
          const control = d.tree().nodes.find(n => n.role === 7 && n.text.includes('cedar.example') && !(n.flags & 8))
          if (!control) return null
          d.pen.focus({ preventScroll: true })
          await d.act(control.id, true)
          return d.focus?.id === control.id
        })
        check('a row can receive keyboard focus', row)
        const quiet = await p.evaluate(() => {
          const d = demo.all.laptop
          return [{}, { shiftKey: true, ctrlKey: true }, { shiftKey: true, isComposing: true }].every(extra =>
            d.pen.dispatchEvent(new KeyboardEvent('keydown', { key: 'F10', bubbles: true, cancelable: true, ...extra })))
        })
        check('ordinary F10, other shortcuts and composition stay with the browser', quiet)
        await p.keyboard.press('Shift+F10')
        await p.waitForSelector('#laptop .rowmenu', { timeout: 4000 })
        check('Shift+F10 opens the focused row menu', (await lines(p)).join() === 'Share,Add to decoy')
        await p.keyboard.press('Escape')
        await p.waitForSelector('#laptop .rowmenu', { state: 'detached' })
        check('Escape returns to input in the same device', await p.evaluate(() => document.activeElement === demo.all.laptop.pen))
        await p.keyboard.press(process.env.CHANNEL ? 'Shift+F10' : 'ContextMenu') // Playwright's driver for Firefox does not know the Menu key.
        await p.waitForSelector('#laptop .rowmenu', { timeout: 4000 })
        check('the Menu key returns to the same row', (await lines(p)).join() === 'Share,Add to decoy')
        await p.keyboard.press('Escape')
        await p.waitForSelector('#laptop .rowmenu', { state: 'detached' })
      }
      await right(t, 'laptop', 'cedar.example'); check('the right button opens a row\'s menu', (await lines(p)).join() === 'Share,Add to decoy', (await lines(p)).join(', ')); await shot('menu')
      await p.keyboard.press('Escape'); await p.waitForTimeout(400); check('Escape closes it', await p.locator('.rowmenu').count() === 0)
      await right(t, 'laptop', 'cedar.example'); await p.keyboard.press('ArrowDown'); await p.keyboard.press('Enter'); await sees('what was chosen by the keyboard was done', 'laptop', /In decoy/); await p.waitForTimeout(900)
      await right(t, 'laptop', 'cedar.example'); check('and the menu says so', (await lines(p)).includes('Remove from decoy'), (await lines(p)).join(', ')); await p.keyboard.press('Escape'); await p.waitForTimeout(300)
      await go('laptop', 'decoy'); await sees('the decoy\'s page has it', 'laptop', /cedar\.example/)
    },
    /// Another name opens the decoy vault, which looks like a real one.
    async decoy(t) {
      const { p, until, dev } = t, { go, put, sees } = more(t)
      await vault(t); await save(t, 'laptop', 'cedar.example'); await save(t, 'laptop', 'ember.example'); await until('phone', 'ember.example'); await right(t, 'laptop', 'cedar.example'); await p.click('.rowmenu button:text-is("Add to decoy")'); await sees('shown in the decoy', 'phone', /In decoy/)
      await p.waitForTimeout(800); await go('laptop', 'Lock'); await until('laptop', 'locked | '); await unlock(t, 'Another name entirely'); await sees('another name opens a vault with that one alone', 'laptop', /cedar\.example/)
      check('and nothing says that it is a decoy', !/ember|decoy vault/.test(await dev('laptop', 'text')) && await dev('laptop', 'entries') === 1)
    },
    /// Files: one added, seen, opened large, put into a folder by the menu and by the hand; a photo that is no PNG.
    async files(t) {
      const { p, click, type, until, dev, shot } = t, { go, sees } = more(t)
      await vault(t)
      const drop = (name, type) => p.evaluate(async ([name, type]) => {
        const bytes = type === 'text/plain' ? new TextEncoder().encode('A made-up note\nin two lines.') : new Uint8Array(await (await new Promise(r => { const c = document.createElement('canvas'); c.width = 1200; c.height = 700; const g = c.getContext('2d'); g.fillStyle = '#26c'; g.fillRect(0, 0, 1200, 700); g.fillStyle = '#fc3'; g.fillRect(200, 200, 300, 300); c.toBlob(r, type) })).arrayBuffer())
        const d = new DataTransfer(), r = document.querySelector('#laptop .screen').getBoundingClientRect(), at = { bubbles: true, cancelable: true, clientX: r.x + r.width / 2, clientY: r.y + r.height / 2, dataTransfer: d }; d.items.add(new File([bytes], name, { type }))
        document.body.dispatchEvent(new DragEvent('dragover', at)); document.body.dispatchEvent(new DragEvent('drop', at))
      }, [name, type])
      for (const [n, k] of [['note.txt', 'text/plain'], ['sky.jpg', 'image/jpeg']]) { await drop(n, k); await until('laptop', 'Add file'); 
        // The app dims Save for the moment in which the vault is being written: a press then does nothing, as on a Mac.
        for (let i = 0; i < 5 && /Add file/.test(await dev('laptop', 'text')); i++) { if (await t.spot('laptop', 'Save')) await click('laptop', 'Save'); await p.waitForTimeout(1200) }
        await until('laptop', 'Export'); await click('laptop', 'Back'); await p.waitForTimeout(500)
      }
      await go('laptop', 'Files', 'Add', 'New Folder', 'Folder name'); await type('Papers'); await go('laptop', 'Create'); await until('laptop', 'Papers'); await p.waitForTimeout(500)
      await right(t, 'laptop', 'note'); await p.click('.rowmenu button[aria-haspopup]'); await p.waitForTimeout(200); await shot('move'); await p.click('.rowmenu .sub button:text-is("Papers")'); await sees('Move to, in a file\'s menu', 'laptop', /Papers, 1 item/)
      const a = await t.spot('laptop', 'sky'), b = await t.spot('laptop', 'Papers')
      await p.mouse.move(a[0], a[1]); await p.mouse.down(); await p.mouse.move(a[0], a[1] + 14, { steps: 4 }); await p.mouse.move(b[0], b[1], { steps: 8 }); await p.waitForTimeout(400); await shot('carry'); await p.mouse.up(); await sees('a file carried onto a folder', 'laptop', /Papers, 2 items/)
      await go('laptop', 'Papers', 'sky'); await until('laptop', 'Preview of'); await p.waitForTimeout(500); await shot('file'); await click('laptop', 'Preview of'); await p.waitForSelector('#laptop .look img'); await p.waitForTimeout(300); await shot('look')
      check('Quick Look shows the picture, a JPEG', await p.evaluate(() => document.querySelector('.look img').naturalWidth) === 1200); await p.click('.look button'); await p.waitForTimeout(500); check('closed, it is gone', await p.locator('.look').count() === 0)
      await go('laptop', 'Export'); await p.waitForSelector('#shelf li'); check('Export gives the file', /sky\.jpg/.test(await p.textContent('#shelf ul')))
      await until('phone', 'Search'); await go('phone', 'Files'); await sees('the folder is on the phone', 'phone', /Papers, 2 items/)
    },
    /// The camera: a code held before it here; refused, and allowed again.
    async camera(t) {
      const { p, shot } = t, { go, put, sees } = more(t)
      await vault(t); await go('laptop', 'Add', 'Login'); await put('laptop', 'Site', 'code.example'); await go('laptop', 'Scan QR code'); await p.waitForSelector('#laptop .camera'); await p.waitForTimeout(300); await shot('sheet')
      await p.click('.camera button:has-text("Show it")'); await sees('a 2FA code by the camera', 'laptop', /seconds? left/); await p.waitForTimeout(600); check('and the camera is off', await p.locator('.camera').count() === 0); await go('laptop', 'Cancel')
      if (APP) return // The rest is by the page's buttons for what a system says.
      await play(t, 'Refuse the camera'); await go('laptop', 'Add', 'Wi-Fi', 'Scan'); await sees('refused, the app says so', 'laptop', /not allowed to use the camera/); await go('laptop', 'Open Camera Settings'); await p.waitForTimeout(400); await go('laptop', 'Cancel'); await go('laptop', 'Scan'); await p.click('.camera button:has-text("Show it")'); await sees('allowed again: a Wi-Fi network by its code', 'laptop', /Harbour Cafe/); await go('laptop', 'Save'); await sees('and its code to show', 'laptop', /Show QR|QR code/)
      await play(t, 'Open a 2FA link'); await sees('an otpauth link opened on the computer', 'laptop', /Example/)
    },
    /// Codes brought over from Google Authenticator by the camera.
    async codes(t) {
      const { p } = t, { go, sees, talk } = more(t)
      await vault(t); await go('laptop', 'Add', 'Import Codes'); await talk(); await go('laptop', 'Scan codes'); await p.click('.camera button:has-text("Show it")'); await sees('codes of Google Authenticator', 'laptop', /1 read/); await go('laptop', 'Done'); await sees('and what is in them', 'laptop', /Example|example/); await talk()
    },
    async dates(t) {
      const { p, shot } = t, { go, sees } = more(t)
      await vault(t); await go('laptop', 'Add', 'ID', 'Add date of birth'); await p.waitForSelector('#laptop input.day'); await p.waitForTimeout(300); await shot('field'); await p.fill('#laptop input.day', '1990-02-28'); await t.settled(); await sees('the day chosen in the browser\'s field is the app\'s', 'laptop', /28 Feb 1990|Feb 28, 1990/)
    },
    async help(t) {
      const { p, dev, shot } = t, { go, sees } = more(t)
      await p.click('#laptop .screen', { position: { x: 300, y: 300 } }); await p.keyboard.press('Control+?'); await p.waitForFunction(() => demo.all.help?.said.nodes.length > 3); await sees('Command-? opens Vulti Help', 'help', /Getting started/); await shot('help')
      await go('help', 'Unlocking'); await sees('a page of it', 'help', /^help \| .*Unlocking/s); await p.click('#helpclose'); await p.waitForFunction(() => !demo.all.help && document.getElementById('help').hidden, null, { timeout: 5000 }).catch(() => {}); check('it closes', await p.evaluate(() => document.getElementById('help').hidden))
    },
    /// The key's picture pulled out of the window onto the page, and what it opens.
    async pulled(t) {
      const { p, until, shot, dev } = t, { go, put, sees } = more(t)
      await go('laptop', 'Add vault', 'This computer, a phone', 'Continue'); await put('laptop', 'Vault name', 'Pull'); await put('laptop', 'Vault name again', 'Pull'); await go('laptop', 'Create vault'); await p.waitForFunction(() => demo.all.laptop.code); await holdUp(p, 'phone'); await until('laptop', 'emergency key')
      await go('laptop', 'QR code'); await put('laptop', 'Passphrase', 'made up words'); await put('laptop', 'Repeat passphrase', 'made up words'); await go('laptop', 'Make code'); await until('laptop', 'Your emergency code'); await p.waitForTimeout(700)
      const n = await p.evaluate(() => { const l = demo.all.laptop, b = l.said.nodes.find(n => n.text === 'Vulti code'), r = l.screen.getBoundingClientRect(), z = r.width / l.width; return [r.x + (b.x + b.w / 2) * z, r.y + (b.y + b.h / 2) * z] })
      await p.mouse.move(n[0], n[1]); await p.mouse.down(); await p.mouse.move(n[0] + 30, n[1], { steps: 5 }); await p.waitForFunction(() => demo.all.laptop.has?.key); await p.mouse.move(1300, 860, { steps: 10 }); await p.mouse.up(); await p.waitForSelector('#shelf li', { timeout: 8000 }).catch(() => {}); check('the key pulled out of the window lies on the shelf', /Emergency code/.test(await p.textContent('#shelf ul')))
      await go('laptop', 'Check code'); await until('laptop', 'Choose image'); await p.click('#shelf li button:has-text("Give to laptop")'); await sees('and what was pulled out is the key', 'laptop', /Passphrase/)
    },
    async health(t) {
      const { p, click, until, dev, shot } = t, { go, put, sees, act } = more(t)
      await vault(t); for (const [site, pw] of [['one.example', 'password'], ['two.example', 'password'], ['three.example', 'Quite-l0ng and made up!']]) { await go('laptop', 'Add', 'Login'); await put('laptop', 'Site', site); await put('laptop', 'Username', 'ada'); await put('laptop', 'Password', pw); await go('laptop', 'Save'); await until('laptop', site) }
      await go('laptop', 'Password health'); await sees('reused and weak passwords', 'laptop', /Reused, 2 logins.*Weak, 2 logins/s); await shot('report'); await go('laptop', 'Back', 'Settings'); await act('laptop', 'Password health'); await p.waitForTimeout(500); await act('laptop', 'Check for breached passwords'); await p.waitForTimeout(1200); for (let i = 0; i < 3 && !/one\.example/.test(await dev('laptop', 'text')); i++) { await p.keyboard.press('Escape'); await p.waitForTimeout(500) } await go('laptop', 'one.example'); await sees('one that is on the stand-in\'s list of breaches', 'laptop', /leaked password lists/)
    },
    async notes(t) {
      const { p, click, type, until, shot } = t, { go, sees } = more(t)
      await vault(t); await go('laptop', 'Files', 'Add', 'New Note'); await type('Shopping'); await p.keyboard.press('Enter'); await type('milk and '); await go('laptop', 'Bold'); await type('bread'); await go('laptop', 'Bold'); await p.keyboard.press('Enter'); await go('laptop', 'Checklist'); await type('eggs'); await p.waitForTimeout(400); await shot('typed')
      await go('laptop', 'Back'); await sees('a note, saved as it was typed', 'laptop', /Shopping, Secure note/); await go('phone', 'Files'); await until('phone', 'Shopping'); await go('phone', 'Shopping'); await p.waitForTimeout(600); await shot('phone'); await sees('and on the phone', 'phone', /Shopping.*Heading/s)
      await go('phone', 'Back'); await right(t, 'laptop', 'Shopping'); check('a note\'s menu', (await lines(p)).length > 1, (await lines(p)).join(', ')); await p.keyboard.press('Escape'); await p.waitForTimeout(400)
    },
    /// Another person: a phone with no part of this vault gets what is shared with it, gives a change back, and is removed.
    async member(t) {
      const { p, until, dev, shot } = t, { go, put, sees, act } = more(t)
      await vault(t); await save(t, 'laptop', 'amber.example'); await p.click('#morephone'); await p.waitForFunction(() => demo.all.phone2?.said.screen === 'locked')
      await go('laptop', 'Settings'); await act('laptop', 'Sharing', 'Logins'); await sees('what is shared, by kind', 'laptop', /Logins, 1 of 1 shared/); await act('laptop', 'Show share code'); await p.waitForFunction(() => demo.all.laptop.code); await shot('code'); await p.waitForSelector('#phone2 .under button'); await holdUp(p, 'phone2'); await until('laptop', 'Share with Phone 2'); await go('laptop', 'Share'); await sees('shared with another person\'s phone', 'laptop', /Shared with Phone 2/); await go('laptop', 'Done'); await until('phone2', 'Shared by Laptop'); await go('phone2', 'Done')
      await put('phone2', 'Site, App or File', 'amber.example'); await go('phone2', 'Get'); await sees('who finds the shared login', 'phone2', /Copy password/); await shot('found')
    },
    async accounts(t) {
      const { p, shot } = t, { go, put, sees, act } = more(t)
      await vault(t); await save(t, 'laptop', 'amber.example'); await play(t, 'Second account'); await p.waitForFunction(() => demo.all.phone2?.said.screen === 'locked'); await p.waitForTimeout(800)
      await go('laptop', 'Settings'); await act('laptop', 'Sharing'); await sees('the other account of this computer', 'laptop', /Ben, Account here/); await act('laptop', 'Logins', 'Share'); await sees('shared with it', 'laptop', /Ben, Account here · Nothing received yet/); await p.waitForTimeout(800)
      await p.selectOption('#around select', 'phone2'); await p.evaluate(() => demo.all.phone2.sys(4)); await sees('which is offered it: Use, Not now', 'phone2', /Ada shared logins with you · Use · Not now/); await shot('offer'); await go('phone2', 'Use'); await p.waitForTimeout(900); await put('phone2', 'Site, App or File', 'amber.example'); await go('phone2', 'Get'); await sees('taken, it finds the login', 'phone2', /Copy password/)
    },
    async bots(t) {
      const { p, until, shot } = t, { go, put, sees, tab, wait, act } = more(t)
      await vault(t); await save(t, 'laptop', 'amber.example'); await p.click('#morephone'); await p.waitForFunction(() => demo.all.phone2?.said.screen === 'locked')
      await go('laptop', 'Settings'); await act('laptop', 'Sharing', 'Logins', 'Show share code'); await p.waitForFunction(() => demo.all.laptop.code); await p.waitForSelector('#phone2 .under button'); await holdUp(p, 'phone2'); await until('laptop', 'Share with Phone 2'); await go('laptop', 'Share'); await until('laptop', 'Shared with Phone 2'); await go('laptop', 'Done'); await until('phone2', 'Shared by'); await go('phone2', 'Done'); await go('laptop', 'Settings'); await act('laptop', 'Sharing')
      await tab('Bot'); await p.click('#programs button:text-is("Make Phone 2 a bot")'); await sees('a member that is a bot', 'laptop', /Phone 2, Bot|Phone 2.*Bot/s); await act('laptop', 'Phone 2'); await sees('its logins: ask first or always available', 'laptop', /Ask first.*Always available/s); await p.click('#programs button:text-is("It asks for logins")'); await sees('the bot asks', 'laptop', /Phone 2 wants 1 login.*1 day.*1 year/s); await shot('ask')
      await p.waitForTimeout(1300); await go('laptop', '1 week', 'Allow'); await sees('allowed for a week, on its page', 'laptop', /End access/); await shot('allowed'); await go('laptop', 'End access'); await p.waitForTimeout(700); check('and ended', !/End access/.test(await t.dev('laptop', 'text')))
    },
    /// What is read in an example picture; passwords from a CSV.
    async scans(t) {
      const { p, dev, shot } = t, { go, sees, example } = more(t)
      await vault(t); await go('laptop', 'Add', 'Card', 'Scan card'); await example('card.png'); await sees('a card read from a picture', 'laptop', /ADA EXAMPLE.*09\/31/s); await shot('card'); await go('laptop', 'Save'); await sees('saved, with its photo', 'laptop', /Edit/)
      await go('laptop', 'Back', 'Add', 'ID', 'Scan ID'); await example('passport.png'); await sees('a passport read from a picture', 'laptop', /Passport.*Anna Maria Eriksson.*L898902C3/s); await go('laptop', 'Cancel')
      await go('laptop', 'Add', 'Import Passwords'); await example('passwords.csv'); await sees('a CSV, looked at first', 'laptop', /New · 2 logins/); await go('laptop', 'Import'); await sees('and imported', 'laptop', /Imported 2 logins/)
    },
    /// The browser's extension over example websites: fill, search, add, edit, generate, save after a sign-in, a 2FA code.
    async extension(t) {
      const { p, until, dev, shot } = t, { wait, tab } = more(t), s = said(p), out = () => p.textContent('.popup .out'), press = async (where, name) => { await p.click(`#programs ${where} button:text-is("${name}")`); await p.waitForTimeout(300) }
      await vault(t); await save(t, 'laptop', 'amber.example'); await until('phone', 'amber.example'); await tab('Browser extension')
      await wait('the extension knows that the app is open', () => p.textContent('.popup .state'), /is open/); await press('.popup', 'Logins for this site'); await wait('it finds the site\'s login', out, /ada/); await shot('popup'); await press('.out', 'Fill'); check('and fills it', await p.inputValue('.website input[type=password] >> nth=0') === 'Made-up 1!')
      await press('.website', 'Generate a password'); await wait('a password made by Vulti', s, /made by Vulti/); await press('.website', 'Sign in'); await wait('after signing in with it: Save?', () => p.textContent('.bar'), /Save ada/); await press('.bar', 'Save'); await wait('saved', s, /Saved/)
      await p.selectOption('.address select', 'bridge.example'); await p.waitForTimeout(700); await press('.popup', 'Add a login'); await p.fill('.out input >> nth=0', 'eve'); await press('.out', 'Generate'); await p.waitForTimeout(700); await press('.out', 'Save'); await until('laptop', 'bridge.example, eve'); check('a login added in the popup', true)
      await press('.popup', 'Logins for this site'); await wait('found', out, /eve/); await press('.out', 'Edit'); await p.fill('.out input >> nth=0', 'eva'); await press('.out', 'Save'); await until('laptop', 'bridge.example, eva'); check('and edited', true)
      // The answer to a Save comes late: it may empty its own form, not the one opened meanwhile.
      await p.waitForTimeout(700); await press('.popup', 'Logins for this site'); await wait('found again', out, /eva/); await press('.out', 'Edit')
      await p.evaluate(() => { const b = n => [...document.querySelectorAll('.popup button')].find(x => x.textContent === n); b('Save').click(); b('Save a 2FA code').click() }); await p.waitForTimeout(2000); check('a form opened while another is saved stays', await p.locator('.out input').count() === 1)
      await press('.popup', 'Save a 2FA code'); await p.fill('.out input', 'JBSWY3DPEHPK3PXP'); await press('.out', 'Save'); await wait('a 2FA code of the site', s, /Code saved/); await p.fill('.popup > .line input', 'amber'); await p.keyboard.press('Enter'); await wait('its search', out, /amber\.example/)
      await p.evaluate(() => demo.all.laptop.lock()); await until('laptop', 'locked | '); await p.selectOption('.address select', 'amber.example'); await p.waitForTimeout(700); await press('.popup', 'Logins for this site'); await wait('while Vulti is locked too', out, /ada/)
    },
    async autofill(t) {
      const { p, until, shot } = t, { go, wait, sees, tab } = more(t), s = said(p), press = name => p.click(`#programs .website button:text-is("${name}")`), up = () => p.evaluate(() => demo.all.fill?.said.nodes.map(n => n.text).join(' ') || '')
      await vault(t); await save(t, 'laptop', 'amber.example'); await until('phone', 'amber.example'); await tab('AutoFill')
      await press('Password from Vulti'); await wait('a password by AutoFill', s, /Filled by AutoFill/); check('the login\'s own', await p.inputValue('.website input[type=password]') === 'Made-up 1!')
      await p.selectOption('.address select', 'shop.example'); await press('Password from Vulti'); await wait('for a site without one, its panel', up, /Vulti/); await shot('panel'); await go('fill', 'Cancel'); await wait('closed', s, /Closed/)
      await press('Make a passkey'); await wait('the panel for a new passkey', up, /Save a passkey/); await shot('passkey'); await go('fill', 'Save'); await wait('a passkey is made', s, /was made/); await press('Sign in with a passkey'); await wait('its panel', up, /Sign in to shop/); await p.waitForTimeout(500); await go('fill', 'ada'); await wait('the website checked the signature', s, /checked the signature/)
      await p.evaluate(() => demo.all.laptop.lock()); await until('laptop', 'locked | '); await unlock(t); await sees('after the next unlock it is in the vault', 'laptop', /shop\.example/)
    },
    async agent(t) {
      const { p, until, dev, shot } = t, { go, wait, tab } = more(t), l = log(p), call = async (name, args = {}) => { await p.selectOption('#programs .line select', 'vulti_' + name); for (const k in args) await p.fill(`#programs .args input[data-key="${k}"]`, String(args[k])); await p.click('#programs button:text-is("Call")') }
      await vault(t); await save(t, 'laptop', 'amber.example'); await until('phone', 'amber.example'); await tab('AI agent'); await p.waitForFunction(() => document.querySelectorAll('#programs .line select option').length > 5); check('an agent sees the app\'s tools', await p.locator('#programs .line select option').count() === 20)
      await call('request_access', { reason: 'Tidy up' }); await until('laptop', 'Let an agent work'); await shot('ask'); await p.waitForTimeout(1300); await go('laptop', 'amber.example', 'Allow'); await wait('allowed by the person, it gets the login', l, /"login_id":"/); const id = /"login_id":"([^"]+)"/.exec(await l())[1]
      await call('set_label', { login_id: id, label: 'shopping' }); await wait('a label by the agent', l, /"label":"shopping"}/); await call('start_rotation', { login_id: id }); await wait('a new password begun', l, /"rotation_id":"/); const r = /"rotation_id":"([^"]+)"/.exec(await l())[1]
      await call('arm_fill', { rotation_id: r, form: 'change' }); await wait('the form is to be filled', l, /"state":"armed"/); check('no password in anything it was told', !/Made-up/.test(await l()))
      await tab('Browser extension'); await wait('the website\'s form is filled for the agent', said(p), /Filled for an agent: the change-password form/); await shot('filled'); await tab('AI agent'); await p.waitForFunction(() => document.querySelectorAll('#programs .line select option').length > 5); await call('commit_rotation', { rotation_id: r }); await wait('the agent changed the password', l, /"state":"committed"/)
      await go('laptop', 'End'); await p.waitForTimeout(600); await call('list_logins'); await wait('ended by the person, it has no access', l, /No access yet/)
    },
    /// ssh and git, and the server that checks what they bring.
    async sshes(t) {
      const { p, until, shot, dev } = t, { go, wait, tab, esc, act } = more(t), l = log(p)
      await vault(t); await go('laptop', 'Settings'); await act('laptop', 'SSH agent'); await p.waitForTimeout(500); await act('laptop', 'SSH agent'); await p.waitForFunction(() => demo.all.laptop.has?.agent); check('the agent is on', true); await esc(); await esc()
      const key = async kind => { await go('laptop', 'Add', 'Secret key', 'SSH key', kind); await p.waitForTimeout(500); await go('laptop', 'Save'); await until('laptop', 'Copy public key'); await esc() }
      await key('New key on this Mac'); await tab('ssh'); await p.click('#programs button:text-is("ssh-add -l")'); await wait('ssh lists the key', l, /ecdsa-sha2-nistp256/); await p.click('#programs button:text-is("ssh ada@server.example")'); await wait('ssh signs in: the server checked the signature', l, /Welcome to server\.example/)
      await key('New key for two devices'); await p.click('#programs button:text-is("git push")'); await until('phone', 'Sign once'); await shot('two'); await go('phone', 'Sign once'); await wait('with a key of two devices, once the phone said yes', l, /Welcome to git\.example/)
    },
    /// What a login has: 2FA by a typed key, a label, another address, its history, retired and back, deleted; sorted, one kind alone, found.
    async logins(t) {
      const { p, until, dev, shot } = t, { go, put, sees, act, esc, talk } = more(t)
      await vault(t); await save(t, 'laptop', 'amber.example'); await save(t, 'laptop', 'birch.example'); await go('laptop', 'amber.example'); await act('laptop', 'Edit')
      await act('laptop', 'Enter setup key'); await p.waitForTimeout(400); await put('laptop', 'Setup key', 'JBSWY3DPEHPK3PXP'); await go('laptop', 'Add'); await sees('a 2FA code by its setup key', 'laptop', /seconds? left/); await act('laptop', 'Generate password', 'Save'); await sees('the login has its code', 'laptop', /Copy code/); await talk(); await shot('page')
      await act('laptop', 'Reveal'); await sees('revealed', 'laptop', /Hide/); await sees('the password before it', 'laptop', /Password history \(1\)/)
      await act('laptop', 'Retire'); await sees('retired: out of the list', 'laptop', /Password health(?!.*amber\.example).*birch\.example/s); await go('laptop', 'Sort'); await sees('the ways to sort', 'laptop', /Name.*Newest.*Label/s); await talk(); await go('laptop', 'Retired'); await until('laptop', 'amber.example'); await go('laptop', 'amber.example'); await act('laptop', 'Restore'); await sees('and restored', 'laptop', /Retire/)
      await act('laptop', 'Delete'); await p.waitForTimeout(400); await talk(); await act('laptop', 'Delete'); await p.waitForTimeout(800); await talk(); await sees('deleted, here and on the phone', 'phone', /Password health(?!.*amber\.example).*birch\.example/s)
    },
    /// While locked: Get and what it shows, a change, and what is saved for the next unlock.
    async locked(t) {
      const { p, until, dev, shot } = t, { go, put, sees, act, talk } = more(t)
      await vault(t); await save(t, 'laptop', 'amber.example'); await p.waitForTimeout(1500); await go('laptop', 'Lock'); await until('laptop', 'locked | ')
      await put('laptop', 'Site, App or File', 'amber.example'); await go('laptop', 'Get'); await sees('Get finds the login', 'laptop', /Copy password/); await talk(); await shot('found'); await act('laptop', 'Edit'); await put('laptop', 'Username', '.new'); await go('laptop', 'Save'); await p.waitForTimeout(900); await talk()
      await sees('a change while locked waits for a yes', 'laptop', /Approve it at next unlock/); await go('laptop', 'Add', 'Login'); await put('laptop', 'Site', 'later.example'); await put('laptop', 'Username', 'eve'); await put('laptop', 'Password', 'Made-up 9!'); await go('laptop', 'Save'); await sees('saved while locked', 'laptop', /Joins the vault at next unlock/); await talk()
      await unlock(t); await sees('at the next unlock it is in the vault', 'laptop', /later\.example/); await talk(); await go('laptop', 'Inbox'); await talk()
    },
    /// Two vaults on one device, each with a home of its own (`Homes`, account.blood).
    async homes(t) {
      const { p, click, type, until, dev, shot } = t, { go, sees, talk } = more(t), both = async f => { for (const d of ['laptop', 'phone']) await f(d) }
      const lock = () => both(async d => { if (await dev(d, 'open')) { await click(d, 'Lock'); await until(d, 'locked | ') } }), open = async name => { await p.waitForTimeout(1300); await unlock(t, name); await until('phone', 'unlocked | ') }
      await vault(t, 'First'); await save(t, 'laptop', 'amber.example'); await until('phone', 'amber.example'); await lock(); await p.waitForTimeout(1500)
      // Begun and left again: the first is there as it was.
      await go('laptop', 'Add another vault', 'Add vault', 'Teal', 'Done'); await until('laptop', 'Choose your setup'); await shot('begun'); await talk(); await go('laptop', 'Cancel'); await sees('left half way, the first vault is back', 'laptop', /^locked.*Unlock/s); await sees('and another can still be added', 'laptop', /Add another vault/)
      await go('phone', 'Add another vault', 'Scan', 'Blue', 'Done'); await until('phone', 'scanning | ')
      await go('laptop', 'Add another vault', 'Add vault', 'Teal', 'Done', 'This computer, a phone', 'Continue', 'Vault name'); await type('Second'); await click('laptop', 'Vault name again'); await type('Second'); await click('laptop', 'Create vault')
      await p.waitForFunction(() => demo.all.laptop.code); await holdUp(p, 'phone'); await until('phone', 'emergency key')
      await click('phone', 'Saved on my other device'); await until('phone', 'Nothing here yet'); await click('laptop', 'Saved on my other device'); await until('laptop', 'Nothing here yet')
      check('the second vault is empty: nothing of the first in it', await dev('laptop', 'entries') === 0 && await dev('phone', 'entries') === 0)
      await save(t, 'laptop', 'birch.example'); await until('phone', 'birch.example'); await lock(); await p.waitForTimeout(1500)
      await sees('locked, the laptop offers the other one', 'laptop', /Switch to \w+ vault/); await sees('the phone too', 'phone', /Switch to \w+ vault/); await shot('two')
      await both(d => click(d, 'Switch to')); await p.waitForTimeout(1500)
      await open('First'); check('the first, with its own login alone', /amber\.example/.test(await dev('laptop', 'text')) && !/birch/.test(await dev('laptop', 'text')) && !/birch/.test(await dev('phone', 'text')))
      await lock(); await p.waitForTimeout(1500); await both(d => click(d, 'Switch to')); await p.waitForTimeout(1500)
      await open('Second'); check('and back: the second, with its own', /birch\.example/.test(await dev('laptop', 'text')) && !/amber/.test(await dev('laptop', 'text')) && !/amber/.test(await dev('phone', 'text'))); await shot('second')
    },
    /// The app's own page alone (app.html): what is made is there after the page is loaded again, on both devices, with a second vault too; and then all of it is deleted.
    async stays(t) {
      const { p, click, type, until, dev, shot } = t, { go, put, sees, act } = more(t), both = async f => { for (const d of ['laptop', 'phone']) await f(d) }
      const lock = () => both(async d => { if (await dev(d, 'open')) { await click(d, 'Lock'); await until(d, 'locked | ') } })
      await vault(t, 'First'); await save(t, 'laptop', 'amber.example'); await until('phone', 'amber.example')
      await go('laptop', 'amber.example'); await act('laptop', 'Edit', 'Enter setup key'); await put('laptop', 'Setup key', 'JBSWY3DPEHPK3PXP'); await go('laptop', 'Add'); await act('laptop', 'Save'); await sees('a 2FA code', 'laptop', /Copy code/); await go('laptop', 'Back')
      await go('laptop', 'Add', 'Card'); await put('laptop', 'Number', '4111111111111111'); await put('laptop', 'Cardholder', 'Ada Example'); await act('laptop', 'Save'); await sees('a card', 'laptop', /Visa/); await go('laptop', 'Back')
      await go('laptop', 'Files', 'Add', 'New Note'); await type('Shopping'); await p.keyboard.press('Enter'); await type('milk and bread'); await go('laptop', 'Back'); await sees('a note', 'laptop', /Shopping, Secure note/)
      await p.evaluate(async () => { const s = demo.all.laptop.screen, r = s.getBoundingClientRect(), dt = new DataTransfer(); dt.items.add(new File(['made up'], 'paper.txt', { type: 'text/plain' })); const o = { bubbles: true, cancelable: true, dataTransfer: dt, clientX: r.x + r.width / 2, clientY: r.y + r.height / 2 }; s.dispatchEvent(new DragEvent('dragover', o)); s.dispatchEvent(new DragEvent('drop', o)) })
      await until('laptop', 'Add file'); for (let i = 0; i < 6 && /Add file/.test(await dev('laptop', 'text')); i++) { if (await t.spot('laptop', 'Save')) await click('laptop', 'Save'); await p.waitForTimeout(1200) }
      await until('laptop', 'Export'); await go('laptop', 'Back'); await sees('a file', 'laptop', /paper/); await p.waitForTimeout(1500)
      check('the page says that it is kept', await p.textContent('#kept') === 'Kept in this browser.', await p.textContent('#kept'))
      const plain = await p.evaluate(async () => {
        const db = await new Promise(y => { const r = indexedDB.open('vulti-blood-wasm'); r.onsuccess = () => y(r.result) }), all = s => new Promise(y => { const r = db.transaction(s).objectStore(s).getAll(); r.onsuccess = () => y(r.result) })
        const disks = await all('disk'), [key] = await all('key'), text = disks.map(x => new TextDecoder('latin1').decode(x.sealed)).join(''); db.close()
        return { n: disks.length, size: text.length, words: ['VWK1', 'main/vault.bin', 'amber.example', 'Made-up'].filter(w => text.includes(w)), out: key.extractable }
      })
      check('in the browser: two disks, sealed, no word of the vault to be read, and a key that is not handed out', plain.n === 2 && !plain.words.length && plain.out === false, JSON.stringify(plain))
      await t.again()
      check('loaded again, both are there and locked, and the phone is shown', await dev('laptop', 'vault') && await dev('phone', 'vault') && !(await dev('laptop', 'open')) && !(await dev('phone', 'open')) && await p.locator('#phone').isVisible()); await shot('again')
      await unlock(t, 'First'); await until('phone', 'unlocked | ')
      await sees('unlocked by the phone: the login, the card', 'laptop', /Visa.*amber\.example|amber\.example.*Visa/s); await go('laptop', 'amber.example'); await sees('its code', 'laptop', /Copy code/); await go('laptop', 'Back', 'Files'); await sees('the note and the file', 'laptop', /(?=.*Shopping)(?=.*paper)/s)
      await go('laptop', 'paper'); await click('laptop', 'Export'); await p.waitForSelector('#shelf li'); check('and the file has its bytes', await p.evaluate(() => new TextDecoder().decode(demo.shelf.at(-1).bytes)) === 'made up'); await go('laptop', 'Back', 'Passwords')
      await save(t, 'laptop', 'cedar.example'); await until('phone', 'cedar.example', 20000); check('and the two still sync', true)
      // A second vault, and the page loaded again while it is the one in use.
      await lock(); await p.waitForTimeout(1500)
      await go('phone', 'Add another vault', 'Scan', 'Blue', 'Done'); await until('phone', 'scanning | '); await go('laptop', 'Add another vault', 'Add vault', 'Teal', 'Done', 'This computer, a phone', 'Continue', 'Vault name'); await type('Second'); await click('laptop', 'Vault name again'); await type('Second'); await click('laptop', 'Create vault')
      await p.waitForFunction(() => demo.all.laptop.code); await holdUp(p, 'phone'); await until('phone', 'emergency key'); await click('phone', 'Saved on my other device'); await until('phone', 'Nothing here yet'); await click('laptop', 'Saved on my other device'); await until('laptop', 'Nothing here yet')
      await save(t, 'laptop', 'birch.example'); await until('phone', 'birch.example'); await p.waitForTimeout(1200); await t.again()
      await sees('loaded again with two vaults: the other is offered', 'laptop', /Switch to (Gold|Red) vault/); await unlock(t, 'Second'); await until('phone', 'unlocked | '); await sees('the second, with its own login alone', 'laptop', /birch\.example(?!.*amber)/s)
      await lock(); await p.waitForTimeout(1500); await both(d => click(d, 'Switch to')); await p.waitForTimeout(1500); await unlock(t, 'First'); await until('phone', 'unlocked | '); await sees('and the first, with all of it', 'laptop', /(?=.*cedar\.example)(?=.*Visa)(?!.*birch)/s)
      await p.click('#restart'); await p.click('#surenot'); check('Cancel deletes nothing', await dev('laptop', 'open'))
      await p.click('#restart'); await p.click('#surely'); await p.waitForFunction(() => demo.ready && demo.all.laptop.said.screen && !demo.all.laptop.vault, null, { timeout: 30000 }); check('Delete everything: no vault', /Add vault/.test(await dev('laptop', 'text')))
      await p.waitForTimeout(800); await t.again(); check('nor after the page is loaded again', !(await dev('laptop', 'vault')) && !(await dev('phone', 'vault')))
      // The frame that holds the page changes its size while the module is still on its way.
      const size = p.viewportSize(), slow = t.again(); for (let i = 0; i < 40; i++) { await p.setViewportSize({ width: size.width - i % 2 * 60, height: size.height }).catch(() => {}); await p.waitForTimeout(15) } await slow; await p.setViewportSize(size); await p.waitForTimeout(500); t.reloaded()
      check('resized while it starts, it runs all the same', await p.locator('#loading').isHidden())
      const q = await p.context().newPage(); await q.goto(p.url()); await q.waitForFunction(() => /another tab/.test(document.getElementById('loading').textContent), null, { timeout: 15000 }); check('a second tab is told that the app is open already', true); await q.close(); t.reloaded()
    },
    /// What somebody does who tries the app (reports/production/try-it.md): a vault, a login, lock, unlock, find it; and the page loaded again.
    async again(t) {
      const { p, until, dev } = t, { go, put, sees } = more(t)
      await vault(t, 'Try'); await save(t, 'laptop', 'amber.example'); await until('phone', 'amber.example'); await go('laptop', 'Lock'); await until('laptop', 'locked | '); await unlock(t, 'Try')
      await put('laptop', 'Search', 'amber'); await sees('locked, unlocked, the login is found', 'laptop', /amber\.example/)
      const before = await p.evaluate(() => performance.timeOrigin); await p.reload(); await p.waitForFunction(() => window.demo?.ready && demo.all.laptop.said.screen, null, { timeout: 60000 }); await p.waitForTimeout(800); t.reloaded()
      check('loaded again, nothing is left: the app in a page keeps nothing', await p.evaluate(b => performance.timeOrigin > b, before) && !(await dev('laptop', 'vault')) && !(await dev('phone', 'vault')) && /Add vault/.test(await dev('laptop', 'text')))
      await vault(t, 'Anew'); check('and a new vault is made', await dev('laptop', 'open') && await dev('phone', 'open'))
    },
    /// The vault's own files: a backup, saved and given back; everything as CSV.
    async backup(t) {
      const { p, until, dev, shot } = t, { go, put, sees, act, talk, esc } = more(t)
      await vault(t); await save(t, 'laptop', 'amber.example'); await go('laptop', 'Settings'); await act('laptop', 'Backup and export'); await act('laptop', 'Save encrypted backup'); await p.waitForSelector('#shelf li', { timeout: 15000 }).catch(() => {}); await talk(); check('a backup, saved', /Vulti backup.*vultibackup/.test(await p.textContent('#shelf ul')))
      await act('laptop', 'Export passwords as CSV'); await sees('a warning before the CSV', 'laptop', /plain text/); await act('laptop', 'Export CSV'); await p.waitForFunction(() => demo.shelf.length === 2); await p.waitForTimeout(500); const csv = await p.evaluate(() => new TextDecoder().decode(demo.shelf[1].bytes)); check('everything as CSV', /amber\.example.*ada.*Made-up 1!/.test(csv), csv.slice(0, 200)); await act('laptop', 'Move CSV to Trash'); await p.waitForTimeout(700); check('the CSV to the Trash: off the shelf', await p.evaluate(() => demo.shelf.length) === 1)
      await esc(); await esc(); await esc(); await go('laptop', 'Settings'); await act('laptop', 'Backup and export', 'Restore from backup'); await p.waitForSelector('.chooser'); await p.click('.chooser button:has-text("vultibackup")'); await sees('given back, it is read: it says what was missing', 'laptop', /Backup of .*nothing was missing/)
    },
    async settings(t) {
      const { p, until, dev, shot } = t, { go, put, sees, act, talk, esc } = more(t)
      await vault(t); await save(t, 'laptop', 'amber.example'); await until('phone', 'amber.example'); await p.evaluate(() => demo.all.laptop.lock()); await until('laptop', 'locked | '); await unlock(t); await p.waitForTimeout(6500)
      await go('laptop', 'Settings'); await act('laptop', 'Devices and activity'); await p.waitForTimeout(500); await act('laptop', 'Activity'); await sees('the last events', 'laptop', /Unlocked|unlocked/); await talk(); await go('laptop', 'Back'); await act('laptop', 'Edit'); await p.waitForTimeout(600); await sees('a new name for the vault', 'laptop', /Rename vault.*New name again/s); await act('laptop', 'Cancel'); await p.waitForTimeout(500); await act('laptop', 'Delete vault'); await p.waitForTimeout(500); await go('laptop', 'Type DELETE'); await p.keyboard.type('DELETE'); await act('laptop', 'Delete vault'); await until('laptop', 'locked | '); await p.waitForTimeout(700); check('deleted from this device alone', !(await dev('laptop', 'vault')) && await dev('phone', 'vault'))
    },
    /// The rest of a login's form, its kinds and what an item can do.
    async forms(t) {
      const { p, until, dev, shot } = t, { go, put, sees, act, talk, esc } = more(t)
      await go('laptop', 'Help: How Vulti works'); await sees('How Vulti works, by its (?)', 'laptop', /Any 2 pieces together/); await go('laptop', 'Got it')
      await go('laptop', 'Add vault', 'This computer, a phone', 'Continue'); await put('laptop', 'Vault name', 'Gone'); await put('laptop', 'Vault name again', 'Gone'); await go('laptop', 'Create vault'); await p.waitForFunction(() => demo.all.laptop.code); await act('laptop', 'Cancel'); await until('laptop', 'locked | '); check('a set-up cancelled half way', !(await dev('laptop', 'vault')))
      await vault(t); await save(t, 'laptop', 'amber.example'); await go('laptop', 'amber.example'); await act('laptop', 'Edit'); await put('laptop', 'Notes', 'The blue one'); await put('laptop', 'Alternate sites', 'amber.test'); await act('laptop', 'Label'); await p.waitForTimeout(400); await talk(); await act('laptop', 'Finance'); await p.waitForTimeout(400); await act('laptop', 'Method'); await p.waitForTimeout(400); await talk(); await act('laptop', 'Text message'); await p.waitForTimeout(400); await act('laptop', 'Save'); await sees('notes, another address, a label and another two-factor way', 'laptop', /amber\.test|Finance/); await talk()
      await act('laptop', 'Edit', 'Enter setup key'); await put('laptop', 'Setup key', 'JBSWY3DPEHPK3PXP'); await go('laptop', 'Add'); await act('laptop', 'Save'); await sees('a code', 'laptop', /Copy code/); await act('laptop', 'Edit', 'Remove code', 'Save'); await sees('taken off again', 'laptop', /No one-time code|Text message/); await go('laptop', 'Back')
      await go('laptop', 'Add', 'Card'); await put('laptop', 'Number', '4111111111111111'); await put('laptop', 'Cardholder', 'Ada Example'); await act('laptop', 'Save'); await sees('a card and its network', 'laptop', /Visa/); await talk(); await act('laptop', 'Delete'); await p.waitForTimeout(300); await act('laptop', 'Delete'); await p.waitForTimeout(900); await sees('an item deleted', 'laptop', /Password health(?!.*Visa)/s)
      await go('laptop', 'Search'); await p.keyboard.type('amb'); await p.waitForTimeout(500); await talk(); await esc()
    },
    /// Get for what is no login, for nothing, and held for the decoy.
    async gets(t) {
      const { p, until, dev, type } = t, { go, put, sees, act, talk, esc } = more(t)
      // The former fixed point lands on Add when a query has no matches.
      const next = () => go('laptop', 'Clear', 'Site, App or File')
      await vault(t); await save(t, 'laptop', 'amber.example'); await go('laptop', 'Add', 'Wi-Fi'); await put('laptop', 'Network name', 'Attic'); await put('laptop', 'Password', 'made-up-key'); await act('laptop', 'Save'); await until('laptop', 'Edit'); await p.waitForTimeout(2500); await p.evaluate(() => demo.all.laptop.lock()); await until('laptop', 'locked | ')
      await put('laptop', 'Site, App or File', 'Attic'); await go('laptop', 'Get'); await sees('Get finds a Wi-Fi network', 'laptop', /Attic.*(QR|Password)/s); await talk(); await next()
      await type('nobody.example'); await go('laptop', 'Get'); await sees('and says when there is none', 'laptop', /None found/); await talk(); await next()
      await type('amber.example'); await p.waitForTimeout(300)
      const before = await dev('laptop', 'text')
      check('the previous empty result has gone', before.includes('amber.example') && !before.includes('None found'))
      const s = await t.spot('laptop', 'Get'); await p.mouse.move(s[0], s[1]); await p.mouse.down(); await t.settled(); await p.waitForTimeout(900); await p.mouse.up(); await t.settled(); await talk(); await sees('held, it looks in the decoy, which has none of it', 'laptop', /None found/)
      await go('laptop', 'Clear', 'Add', 'Secure note'); await p.waitForTimeout(400); await talk(); await esc(); await go('laptop', 'Add', 'Card'); await p.waitForTimeout(400); await sees('a card added while locked', 'laptop', /Cardholder/); await put('laptop', 'Number', '4111111111111111'); await act('laptop', 'Save'); await sees('joins at the next unlock', 'laptop', /Joins the vault at next unlock/)
    },
    /// Folders and files once more, and a note's table and list.
    async papers(t) {
      const { p, until, dev, type } = t, { go, put, sees, act, talk, esc, example } = more(t)
      await vault(t); await go('laptop', 'Files', 'Add', 'New Folder'); await put('laptop', 'Folder name', 'Papers'); await go('laptop', 'Create'); await p.waitForTimeout(700); await until('laptop', 'Papers'); await talk()
      await right(t, 'laptop', 'Papers'); await p.click('.rowmenu button:text-is("Rename…")'); await until('laptop', 'Rename Folder'); await go('laptop', 'Folder name'); await p.keyboard.press('Control+a'); await type('Bills'); await go('laptop', 'Rename'); await sees('a folder renamed', 'laptop', /Bills/)
      await go('laptop', 'Bills', 'Add', 'Choose from Photos'); await example('photo.png'); await until('laptop', 'Save'); await p.waitForTimeout(900); await talk(); await act('laptop', 'Save'); await until('laptop', 'Export'); await sees('a photo chosen, in the folder', 'laptop', /photo|Photo/i); await act('laptop', 'Edit'); await p.waitForTimeout(400); await talk(); await act('laptop', 'Cancel'); await act('laptop', 'Delete'); await p.waitForTimeout(300); await act('laptop', 'Delete'); await p.waitForTimeout(900); await sees('a file deleted', 'laptop', /Bills(?!.*Export)/s); await talk()
      await go('laptop', 'Back to Files'); await right(t, 'laptop', 'Bills'); await p.click('.rowmenu button:text-is("Delete")'); await p.waitForTimeout(400); await act('laptop', 'Delete'); await p.waitForTimeout(900); await sees('and a folder', 'laptop', /Files(?!.*Bills)/s)
      await go('laptop', 'Add', 'New Note'); await type('List'); await p.keyboard.press('Enter'); await go('laptop', 'Table'); await p.waitForTimeout(500); await go('laptop', 'Picture'); await p.waitForTimeout(600); await talk(); const c = await p.locator('.chooser').count(); if (c) { await example('photo.png'); await p.waitForTimeout(1500) } check('a picture for a note is asked for', c === 1); await t.shot('note'); await go('laptop', 'Back'); await sees('kept', 'laptop', /List, Secure note/)
    },
    /// Settings: the extension's steps, the reminder, a new emergency key, the vault's new name on both.
    async more(t) {
      const { p, until, dev } = t, { go, put, sees, act, talk, esc, tab, wait } = more(t)
      await vault(t); await save(t, 'laptop', 'amber.example'); await until('phone', 'amber.example'); await go('laptop', 'Settings'); await act('laptop', 'AutoFill'); await p.waitForTimeout(500); await act('laptop', 'Chrome'); await sees('the steps for a browser', 'laptop', /extension/i); await talk(); await esc(); if (!/Settings|AutoFill · Back/.test(await dev('laptop', 'text'))) await go('laptop', 'Settings')
      if (!/Privacy/.test(await dev('laptop', 'text'))) { await act('laptop', 'Back'); await p.waitForTimeout(500) }
      await act('laptop', 'Privacy'); await sees('Privacy, from the site\'s own file', 'laptop', /Privacy.{200}/s); await act('laptop', 'Back'); await p.waitForTimeout(500); await act('laptop', 'Decoy'); await p.waitForTimeout(500); await act('laptop', 'Use retired logins as decoy'); await p.waitForTimeout(500); await act('laptop', 'Back'); await p.waitForTimeout(500); await act('laptop', 'Devices and activity'); await p.waitForTimeout(500); await act('laptop', 'Edit'); await until('laptop', 'Rename vault'); await put('laptop', 'New name', 'Other'); await put('laptop', 'New name again', 'Other'); await act('laptop', 'Rename'); await sees('the name is changed with the other device, which opens its Scan page by itself', 'phone', /^scanning/); await p.waitForFunction(() => demo.all.laptop.code); await p.waitForSelector('#phone .under button'); await holdUp(p, 'phone'); await sees('the vault has its new name on both', 'laptop', /· other · shared/); await sees('here too', 'phone', /· other · shared/)
    },
    /// The app in each language, and the guide's own look for buttons in one.
    async tongues(t) {
      const { p, dev, shot } = t
      const was = await dev('laptop', 'text'), seen = new Set([was])
      for (const l of ['de', 'es', 'fr', 'it', 'ja', 'ko', 'nl', 'pl', 'pt-BR', 'zh-Hans']) { await p.selectOption('#tongue', l); await p.waitForFunction(s => demo.all.laptop.tree().nodes.map(n => n.text).join() !== s, was, { timeout: 5000 }); await p.waitForTimeout(500); seen.add(await dev('laptop', 'text')); if (l === 'de' || l === 'ja') await shot(l) }
      check('eleven languages, each its own', seen.size === 11); if (APP) return; await p.selectOption('#tongue', 'de'); await p.waitForTimeout(500); check('the guide names the setup as the app does in German', /Dieser Computer, ein Smartphone/.test(await p.textContent('#say')), await p.textContent('#say')); await p.click('#show'); await p.waitForFunction(() => demo.all.laptop.code, null, { timeout: 20000 }); check('Show me finds its buttons in German', true)
      await p.waitForFunction(() => !document.getElementById('show').disabled); await p.click('#show'); await p.waitForFunction(() => /emergency/.test(demo.all.phone.said.screen), null, { timeout: 20000 }); check('and the phone is held up', true)
    },
  }
}
