// The page, by a mouse and a keyboard in Chromium: each press is a point on a canvas, each letter a key.
//   BROWSER=webkit or firefox for another one; without Chromium there is no swipe and no clipboard check, and Firefox has no phone.
//   NODE_PATH=<where playwright is> node web-demo/test.cjs [folder for pictures]; ONLY=three,later for some visits
// WASM=/path/to/demo.wasm: another module than the page's own.
// BROWSER_PATH selects a locally installed executable for the chosen browser.
// Counts every request the page makes, and says how long things take. Exit 1 if anything is not as it should be.
const fs = require('fs'), http = require('http'), path = require('path'), playwright = require('playwright')
// PAGE: another folder than web-demo/page; BASE: the address of another web server than the test's own, with the files of PAGE.
const HERE = process.env.PAGE || path.join(__dirname, 'page'), OUT = process.argv[2]
const TYPES = { '.js': 'text/javascript', '.wasm': 'application/wasm', '.html': 'text/html', '.css': 'text/css', '.json': 'application/json' }
/// PAGE_NAME=app.html: the app's own page, whose vaults stay in the browser, in place of the one with all the devices.
const ENTRY = process.env.PAGE_NAME || 'index.html', APP = process.env.APP ? true : ENTRY === 'app.html'
// A folder of out.py --host: its worker holds the page's files in a cache of its own, and asks for some by their plain names.
const OWN = fs.existsSync(path.join(HERE, 'sw.js')), PLAIN = /\/(index\.html|link\.html|sw\.js|LICENSES?\.txt|NOTICE\.txt|THIRD-PARTY-NOTICES\.md|icon\.svg|icon-(192|512)\.png)$/
let good = 0, bad = 0
const check = (what, ok, more = '') => { ok ? good++ : bad++; console.log(ok ? 'ok  ' : 'FAIL', what, more) }
const PRESSED = [7, 9, 12, 64, 65, 66, 69, 73]

async function visit(browser, base, name, options, walk) {
  const context = await browser.newContext(options), p = await context.newPage(), asked = [], wrong = []
  context.on('request', r => { if (!/^(blob|data):/.test(r.url())) asked.push(r.url()) })
  p.on('websocket', w => asked.push(w.url())); p.on('pageerror', e => wrong.push(e.message)); p.on('console', m => { if (m.type() === 'error' || m.type() === 'warning') wrong.push(m.text()) })
  await p.goto(base + '/' + ENTRY)
  // Playwright's driver for Mozilla's own Firefox now and then freezes a worker as it attaches to it (seen in 1 load of 14 to 30). Without the driver the same page
  // was ready 200 times of 200 (plain.cjs). So there, and only there, it is loaded again.
  for (let i = 0; process.env.CHANNEL && i < 4; i++) { if (await p.waitForFunction(() => window.demo?.ready, null, { timeout: 12000 }).then(() => true, () => false)) break; console.log('     loaded again: the driver froze it'); asked.length = 0; await p.reload() }
  await p.waitForFunction(() => window.demo?.ready, null, { timeout: 60000 })
  await p.waitForTimeout(300)
  if (APP && name !== 'kept') await p.click('#phones')
  let loaded = asked.length
  // The worker processes messages in order. A read-only reply means that
  // pointer or keyboard events already sent have reached the Blood app.
  const settled = () => p.evaluate(() => demo.ask('info')).then(() => {})
  const t = {
    reloaded: () => { loaded = asked.length },
    /// The page is loaded again, as after a day.
    async again() { await p.reload(); await p.waitForFunction(() => window.demo?.ready && demo.all.laptop.said.screen, null, { timeout: 60000 }); await p.waitForTimeout(900); loaded = asked.length },
    p, settled, dev: (d, f) => p.evaluate(([d, f]) => { const x = demo.all[d]; return f === 'text' ? x.tree().screen + ' | ' + x.tree().nodes.map(n => n.text).filter(Boolean).join(' · ') : x[f] }, [d, f]),
    spot: (d, text) => p.evaluate(([d, text, PRESSED]) => {
      const x = demo.all[d], n = x.tree().nodes.filter(n => n.text && !(n.flags & 8) && (PRESSED.includes(n.role) || [0, 8, 72].includes(n.role)))
      const m = text === 'Show code' ? n.find(q => q.text === text && q.y + q.h < x.height - 90) : n.find(q => q.text === text) || n.find(q => q.text.startsWith(text))
      if (!m) return null
      const r = x.screen.getBoundingClientRect(), z = r.width / x.width
      return [r.x + (m.x + m.w / 2) * z, r.y + (m.y + m.h / 2) * z, m.y + m.h / 2 > x.height - (x.tree().nodes.some(q => /^software key$/.test(q.text) && q.y > x.height - 30) ? 20 : 0) ? m.y + m.h / 2 - x.height / 2 : 0]
    }, [d, text, PRESSED]),
    async click(d, text) {
      const end = Date.now() + 15000
      while (Date.now() < end) {
        if (await t.spot(d, text)) {
          // Further down in the app's own page: the wheel over it, with the device in the window. Then the place itself into the window.
          for (let i = 0; i < 6 && !options.hasTouch && (await t.spot(d, text))?.[2]; i++) {
            await p.locator(`#${d} .screen`).evaluate(e => { const r = e.getBoundingClientRect(); scrollBy(0, r.top + r.height / 2 - innerHeight / 2) })
            const b = await p.locator(`#${d} .screen`).boundingBox(); await p.mouse.move(b.x + b.width / 2, b.y + b.height / 2)
            await p.mouse.wheel(0, (await t.spot(d, text))?.[2] ?? 0); await p.waitForTimeout(500)
          }
          await p.evaluate(y => { if (y > innerHeight - 20 || y < 20) scrollBy(0, y - innerHeight / 2) }, (await t.spot(d, text))?.[1] ?? 100)
          await p.waitForTimeout(350)
          const s = await t.spot(d, text)
          if (s) { options.hasTouch ? await p.touchscreen.tap(s[0], s[1]) : await p.mouse.click(s[0], s[1]); await settled(); await p.waitForTimeout(100); return }
        }
        await p.waitForTimeout(80)
      }
      throw Error(`no "${text}" on the ${d}: ${await t.dev(d, 'text')}`)
    },
    /// On a narrow screen Settings is in the menu More.
    async settings(d) { for (const end = Date.now() + 15000; Date.now() < end && !await t.spot(d, 'Settings') && !await t.spot(d, 'More');) await p.waitForTimeout(80); if (!await t.spot(d, 'Settings')) await t.click(d, 'More'); await t.click(d, 'Settings') },
    async type(text) { await p.keyboard.type(text); await settled() },
    async until(d, text, most = 15000) { const end = Date.now() + most; const there = s => text.endsWith(' | ') ? s.startsWith(text) : s.includes(text); while (!there(await t.dev(d, 'text'))) { if (Date.now() > end) throw Error(`never "${text}" on the ${d}: ${await t.dev(d, 'text')}`); await p.waitForTimeout(60) } },
    shot: n => OUT && p.screenshot({ path: path.join(OUT, `${name}-${n}.png`) }),
  }
  console.log('==', name)
  try { await walk(t) } catch (e) { if (OUT) await p.screenshot({ path: path.join(OUT, `${name}-failed.png`), fullPage: true }).catch(() => {}); check(`the whole path of ${name}`, false, e.stack.slice(0, 900)) }
  const over = await p.evaluate(() => [...document.querySelectorAll('.screen .note, .screen button:not(.camera button)')].map(e => `${e.closest('.device').id} ${e.closest('[class]')?.className}: ${e.textContent}`)); check('the page\'s own words and buttons are on no screen, but the camera\'s', !over.length, over.join(' / '))
  check('no request after it was loaded', asked.length === loaded, `${loaded} while loading; ${asked.slice(loaded).join(' ')}`)
  check('only its own folder was asked', asked.every(u => u.startsWith(base + '/')))
  check('every file is asked for by its build', asked.filter(u => !u.endsWith('/' + ENTRY) && !(OWN && PLAIN.test(u))).every(u => /\?v=[0-9a-f]{8}$/.test(u)))
if (APP) check('in the browser\'s storage: the app\'s own database, and a word that there was a vault', await p.evaluate(async own => Object.keys(localStorage).filter(k => k !== 'vulti-blood-wasm-kept' || localStorage[k] !== '1').length + sessionStorage.length + document.cookie.length + (await caches.keys().catch(() => [])).filter(k => !own || !k.startsWith('vulti-blood ')).length === 0 && ((await indexedDB.databases?.()) || []).every(x => x.name === 'vulti-blood-wasm'), OWN))
  else check('nothing in the browser\'s storage', await p.evaluate(async () => localStorage.length + sessionStorage.length + document.cookie.length + ((await indexedDB.databases?.()) || []).length + (await caches.keys().catch(() => [])).length) === 0)
  check('no error, no warning', !wrong.length, wrong.join(' / '))
  check('no call for a system\'s window', (await p.evaluate(() => demo.ask('info'))).reached.length === 0)
  const { missing } = await p.evaluate(() => demo.ask('info'))
  check('every sign asked for has a drawing', !missing.length, missing.join(' '))
  await context.close()
}

async function byWatch(t) {
  const { p, dev, click, until } = t
  const tell = n => p.evaluate(n => demo.all.watch.told(n), n)
  const face = p.locator('#watch .screen')
  const capture = async name => {
    if (OUT) await face.screenshot({ path: path.join(OUT, 'watch-' + name + '.png') })
  }
  await tell(1)
  await until('watch', 'Be a co-signer')
  await capture('ask')
  const buttons = await p.evaluate(roles => demo.all.watch.tree().nodes.filter(n => roles.includes(n.role) && !(n.flags & 8)), PRESSED)
  const yes = buttons.find(n => n.text === 'Be a co-signer')
  check('the watch asks with just one button', buttons.length === 1 && !!yes, buttons.map(n => n.text).join(', '))
  const center = yes && yes.w === 56 && yes.h === 56 && Math.abs(yes.x + yes.w / 2 - 99) <= 1
  check('the confirmation is centered', center, yes && [yes.x, yes.y, yes.w, yes.h].join(', '))
  if (center) {
    const b = await face.boundingBox()
    for (const x of [61, 137]) {
      await p.mouse.click(b.x + x * b.width / 198, b.y + (yes.y + 28) * b.height / 242)
      await p.waitForTimeout(250)
      check('a tap at ' + x + ' leaves the watch waiting', (await dev('watch', 'text')).includes('Be a co-signer'))
    }
  }
  await click('watch', 'Be a co-signer')
  await until('watch', 'Ready')
  await capture('ready')
  await tell(2)
  await until('watch', 'Unlocked')
  await capture('unlocked')
  await tell(3)
  await until('watch', 'Code sent')
  await capture('code-sent')
  await click('watch', 'Stop being a co-signer')
  await until('watch', 'Cancel')
  await capture('stop')
  await click('watch', 'Cancel')
  await until('watch', 'Stop being a co-signer')
  await click('watch', 'Stop being a co-signer')
  await until('watch', 'Cancel')
  await click('watch', 'Stop')
  await until('watch', 'Add on your phone')
  check('confirmation, both results, cancel and explicit stop', true)
}

async function byWatchKeys({ p, until }) {
  const group = p.locator('#watch .reader')
  const tab = async (name, key = 'Tab') => {
    await p.keyboard.press(key)
    const focused = await group.evaluate(box => box.contains(document.activeElement) && document.activeElement.textContent)
    check(key + ' reaches ' + name, focused === name, String(focused))
    if (focused !== name) throw Error('Watch control unreachable by keyboard')
    const outlined = await p.evaluate(() => {
      const screen = document.querySelector('#watch .screen')
      const ring = getComputedStyle(screen, '::after')
      const node = demo.all.watch.tree().nodes.find(n => 'watch' + n.id === document.activeElement.dataset.node)
      const z = screen.clientWidth / 198
      return node && ring.content !== 'none' && parseFloat(ring.outlineWidth) >= 2 &&
        [['left', node.x], ['top', node.y], ['width', node.w], ['height', node.h]].every(
          ([field, value]) => Math.abs(parseFloat(ring[field]) - value * z) < 1)
    })
    check('focus follows the Blood control ' + name, !!outlined)
  }
  const press = async (key, next) => {
    await p.keyboard.press(key)
    await until('watch', next)
    await p.waitForFunction(text => document.querySelector('#watch .reader').textContent.includes(text), next)
  }
  await p.evaluate(() => demo.all.watch.told(1))
  await until('watch', 'Be a co-signer')
  await group.getByRole('button', { name: 'Be a co-signer' }).waitFor({ state: 'attached' })
  await group.focus()
  await tab('Be a co-signer')
  await press('Enter', 'Ready')
  await tab('Stop being a co-signer')
  await press('Space', 'Cancel')
  await tab('Cancel')
  await tab('Stop')
  await tab('Cancel', 'Shift+Tab')
  await press('Enter', 'Stop being a co-signer')
  await tab('Stop being a co-signer')
  await p.keyboard.press('Tab')
  check('Tab leaves the watch', await group.evaluate(box => !box.contains(document.activeElement)))
}

async function byHand(t) {
  const { p, click, type, until, dev, shot } = t
  await shot('start')
  await click('laptop', 'Add vault'); await click('laptop', 'This computer, a phone'); await click('laptop', 'Continue')
  await click('laptop', 'Vault name'); await type('Demo One'); await click('laptop', 'Vault name again'); await type('Demo One')
  await click('laptop', 'Create vault'); await p.waitForFunction(() => demo.all.laptop.code)
  check('the laptop shows a code', await dev('laptop', 'code'))
  await p.waitForTimeout(1600); await shot('code')
  const f = await p.locator('#phone .shell').boundingBox(), l = await p.locator('#laptop').boundingBox()
  await p.mouse.move(f.x + 4, f.y + 300); await p.mouse.down(); await p.mouse.move(l.x + l.width / 2, l.y + 300, { steps: 8 }); await p.mouse.up()
  await until('phone', 'emergency key'); check('the phone, dragged over it, joined', true)
  await click('phone', 'Saved on my other device'); await until('phone', 'Nothing here yet')
  await click('laptop', 'QR code'); await click('laptop', 'Passphrase'); await type('three demo words'); await click('laptop', 'Repeat passphrase'); await type('three demo words')
  await click('laptop', 'Make code'); await click('laptop', 'Save to Files'); await click('laptop', 'Check code'); await click('laptop', 'Choose image')
  await p.locator('#laptop .chooser button', { hasText: 'Emergency code' }).click()
  await until('laptop', 'Enter its passphrase'); await click('laptop', 'Passphrase'); await type('three demo words'); await click('laptop', 'Check'); await until('laptop', 'unlocked | ', 20000).catch(async () => { await click('laptop', 'Done'); await until('laptop', 'unlocked | ') })
  check('the emergency code was made, saved, read back and checked', true)
  await until('laptop', 'Linked to Phone'); check('both are linked by themselves', true)
  await click('watch', 'Be a co-signer'); await until('watch', 'Ready'); check('the watch (a sketch) says Ready', true)
  for (const [site, user, key] of [['bridge.example', 'ada', ''], ['amber.example', 'ada@mail.example', 'JBSWY3DPEHPK3PXP']]) {
    await click('laptop', 'Add'); await click('laptop', 'Login'); await click('laptop', 'Site'); await type(site); await click('laptop', 'Username'); await type(user); await click('laptop', 'Password'); await type('Made-up 1!')
    if (key) { await click('laptop', 'Enter setup key'); await click('laptop', 'Setup key'); await type(key); await click('laptop', 'Add') }
    await click('laptop', 'Save'); await until('phone', site)
    check(`${site}: typed on the laptop, there on the phone`, true)
  }
  await p.waitForTimeout(400); await shot('list')
  await click('phone', 'Search'); await type('amb'); await p.waitForTimeout(300)
  const found = await dev('phone', 'text'); check('search leaves one', found.includes('amber.example') && !found.includes('bridge.example'))
  await click('laptop', 'Lock'); await until('laptop', 'locked | '); await until('watch', 'Ready')
  await click('laptop', 'Site, App or File'); await type('amber'); await click('laptop', 'Get'); await until('laptop', 'Copy password')
  check('Get, while locked, finds it', (await dev('laptop', 'text')).includes('On your other device'))
  await click('laptop', 'Reveal'); check('Reveal shows what was typed', !(await dev('laptop', 'text')).includes('••••') || (await dev('laptop', 'text')).includes('Hide'))
  await click('phone', 'Show code'); await until('laptop', 'from your other device')
  const a = /(\d{3} \d{3})/.exec(await dev('phone', 'text'))?.[1], b = /(\d{3} \d{3})/.exec(await dev('laptop', 'text'))?.[1]
  const want = await p.evaluate(async () => {
    // RFC 6238 by the browser's own HMAC, for the made-up key.
    const key = Uint8Array.from([72, 101, 108, 108, 111, 33, 222, 173, 190, 239]), m = new DataView(new ArrayBuffer(8)); m.setUint32(4, Math.floor(Date.now() / 30000))
    const h = new Uint8Array(await crypto.subtle.sign('HMAC', await crypto.subtle.importKey('raw', key, { name: 'HMAC', hash: 'SHA-1' }, false, ['sign']), m)), o = h[19] & 15
    const n = ((h[o] & 127) << 24 | h[o + 1] << 16 | h[o + 2] << 8 | h[o + 3]) % 1e6
    return String(n).padStart(6, '0').replace(/(...)(...)/, '$1 $2')
  })
  check('the 2FA code, joined of two halves, on both, is the browser\'s own', a === want && b === want, `${a} ${b} ${want}`)
  // Get's way from one page to the next has ended, and nothing of the page before is left under the card.
  await p.waitForTimeout(1200)
  const left = await p.evaluate(() => {
    const i = document.querySelector('#laptop canvas'), c = new OffscreenCanvas(i.width, i.height).getContext('2d'); c.drawImage(i, 0, 0)
    const w = Math.floor(i.width * 0.7), h = Math.floor(i.height * 0.25), d = c.getImageData(Math.floor(i.width * 0.15), Math.floor(i.height * 0.65), w, h).data
    let n = d.some(x => x) ? 0 : 1e6; for (let y = 0; y < h; y++) for (let x = 1; x < w; x++) { const o = (y * w + x) * 4; if (Math.abs(d[o + 1] - d[o - 3]) > 6) n++ }
    return n
  })
  check('the page before is gone: a plain ground under the card', left === 0, `${left} edges`)
  // The app sizes this button by `measure_text`: the canvas has to be what answers.
  const edit = await p.evaluate(ui => {
    const c = new OffscreenCanvas(9, 9).getContext('2d'); c.font = `600 13px ${ui}`; c.fontKerning = 'none'
    return [demo.all.laptop.tree().nodes.find(n => n.text === 'Edit'), Math.ceil(c.measureText('Edit').width) + 1]
  }, fs.readFileSync(path.join(HERE, 'draw.js'), 'utf8').match(/UI = (['"`])(.*?)\1/)[2])
  check('a button the app measures is as wide as the canvas writes it', Math.abs(edit[0].w - edit[1]) <= 1, `${edit[0].w} ${edit[1]}`)
  await shot('code-asked')
  // The laptop opens by the phone.
  await click('phone', 'Done'); await click('phone', 'Lock'); await until('phone', 'locked | ')
  await click('laptop', 'Site, App or File'); await p.keyboard.press('Control+a'); await p.keyboard.press('Backspace')
  // The empty field keeps the page of Get: Cancel leads home.
  if (!await t.spot('laptop', 'Unlock')) await click('laptop', 'Cancel')
  await click('laptop', 'Unlock'); await click('laptop', 'Vault name'); await type('Demo One'); await click('laptop', 'Unlock'); await p.waitForFunction(() => demo.all.laptop.code)
  await p.click('#phone .under button'); await until('laptop', 'unlocked | '); await until('phone', 'unlocked | ')
  await until('laptop', 'bridge.example'); await until('phone', 'Linked')
  check('unlocked by the other device, both logins there', (await dev('laptop', 'text')).includes('bridge.example') && (await dev('phone', 'text')).includes('Linked'))
  await until('watch', 'Unlocked', 3000); check('the watch says Unlocked', true)
  await p.waitForTimeout(1500); await shot('open')
  await p.click('#restart'); if (APP) { await p.click('#surely'); await p.waitForFunction(() => !demo.ready) } await p.waitForFunction(() => demo.ready && demo.all.phone.said.screen)
  check('Restart demo: no vault anywhere', !(await dev('laptop', 'vault')) && !(await dev('phone', 'vault')) && (await dev('laptop', 'text')).includes('Add vault'))
}

/// By finger: each press a tap on a canvas, the list moved by a swipe.
async function byFinger(t) {
  const { p, click, type, until, dev, shot } = t
  const to = d => p.tap(`#tabs [data-to=${d}]`)
  const focused = () => p.evaluate(() => document.activeElement?.tagName === 'INPUT')
  await click('laptop', 'Add vault'); check('no keyboard for a button', !await focused())
  await click('laptop', 'This computer, a phone'); await click('laptop', 'Continue'); await click('laptop', 'Vault name'); check('the keyboard for a field', await focused())
  await type('Tap'); await click('laptop', 'Vault name again'); await type('Tap'); await click('laptop', 'Create vault')
  await p.waitForFunction(() => demo.all.laptop.code); await to('phone'); await p.tap('#phone .under button'); await until('phone', 'emergency key')
  check('the button under the phone holds it up to the code', true)
  await click('phone', 'Saved on my other device'); await until('phone', 'Nothing here yet'); await to('laptop'); await click('laptop', 'Saved on my other device'); await until('laptop', 'Nothing here yet')
  await to('phone')
  await t.settings('phone'); await until('phone', 'SSH agent'); await until('phone', 'AutoFill'); await click('phone', 'Privacy'); await p.waitForTimeout(800) // a page longer than the phone
  await p.evaluate(() => scrollTo(0, 1e5))
  if ((process.env.BROWSER || 'chromium') !== 'chromium') return
  const s = await p.locator('#phone .screen').boundingBox(), c = await p.context().newCDPSession(p), y = Math.min(s.y + s.height, 844) - 130, last = await p.evaluate(() => demo.all.phone.said.nodes.filter(n => n.text.length > 60).at(-1).text), top = () => p.evaluate(l => demo.all.phone.said.nodes.find(n => n.text === l)?.y ?? -1e4, last)
  const was = await top()
  await c.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: s.x + 100, y }] })
  for (let i = 1; i <= 10; i++) { await c.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x: s.x + 100, y: y - 20 * i }] }); await p.waitForTimeout(16) }
  await c.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] })
  await t.settled()
  await p.waitForTimeout(500)
  check('a swipe moves the page on the phone', await top() < was - 100, `${was} to ${await top()}`)
  await shot('settings')
}

/// By what a screen reader has alone: the page's own buttons and the keyboard, no point on a canvas. Asked for by reports/web/a11y.md.
async function byReader(t) {
  const { p, until } = t, where = () => p.evaluate(() => { const a = document.activeElement; return { body: a === document.body, tag: a.tagName, type: a.type, name: a.getAttribute('aria-label') || a.textContent, value: a.value } })
  // What the browser hands to a screen reader (Chromium's accessibility tree), not what the page's HTML says.
  const cdp = (process.env.BROWSER || 'chromium') === 'chromium' ? await p.context().newCDPSession(p) : null
  const heard = async (role, name) => {
    if (!cdp) return null
    const { nodes } = await cdp.send('Accessibility.getFullAXTree'), n = nodes.find(n => !n.ignored && n.role?.value === role && (n.name?.value || '').startsWith(name))
    return n && { name: n.name.value, value: n.value?.value, description: n.description?.value, ...Object.fromEntries((n.properties || []).map(x => [x.name, x.value.value])) }
  }
  const lost = [], find = (d, text) => p.locator(`#${d} .reader`).locator('button:not([disabled])', { hasText: text }).first()
  const press = async (d, text) => {
    // A worker redraw can outlast the key event. Wait for the reader's
    // activation and focus handoff before typing or looking for the next control.
    await find(d, text).press('Enter', { timeout: 15000 })
    await p.waitForFunction(id => !demo.all[id].pressed, d, { timeout: 60000 })
    if ((await where()).body) lost.push(text)
  }
  await press('laptop', 'Add vault'); await press('laptop', 'This computer, a phone'); await press('laptop', 'Continue')
  await press('laptop', 'Vault name'); let at = await where()
  check('the box has the field\'s name', at.tag === 'INPUT' && at.name === 'Vault name, laptop', at.name); check('and is one for a secret', at.type === 'password')
  await p.keyboard.type('Read'); await p.waitForTimeout(400); at = await where(); check('which holds dots alone', /^•*$/.test(at.value), at.value)
  await press('laptop', 'Vault name again'); await p.keyboard.type('Read'); await p.waitForTimeout(300)
  await press('laptop', 'Create vault'); await p.waitForFunction(() => demo.all.laptop.code)
  await p.locator('#phone .under button').focus(); await p.keyboard.press('Enter'); await until('phone', 'emergency key'); await p.waitForTimeout(600)
  at = await where(); check('after "Hold up to the code" the place is in the phone', !at.body && await p.evaluate(() => document.getElementById('phone').contains(document.activeElement)), `${at.tag} ${at.name}`)
  if (cdp) { const { nodes } = await cdp.send('Accessibility.getFullAXTree'); check('one button to add a phone is told', nodes.filter(n => !n.ignored && n.role?.value === 'button' && /^(Add a phone|.*Phone 2: add)$/.test(n.name?.value || '')).length === 1) }
  for (const d of ['phone', 'laptop']) { await press(d, 'Saved on my other device'); await until(d, 'Nothing here yet') }
  await press('laptop', /^Add$/); await press('laptop', 'Login'); await press('laptop', 'Site'); await p.keyboard.type('reader.example')
  await p.waitForFunction(() => {
    const d = demo.all.laptop
    return document.activeElement === d.pen && d.pen.value === 'reader.example' && d.said.nodes.some(n => n.id === d.focus?.id && n.value === d.pen.value)
  }, null, { timeout: 15000 })
  at = await where(); check('a plain field says its name and its text', at.name.startsWith('Site') && at.value === 'reader.example' && at.type === 'text', JSON.stringify(at))
  if (cdp) { const h = await heard('textbox', 'Site'); check('Chromium tells a reader the field, its text, that it is focused, and the way out', h?.value === 'reader.example' && h.focused === true && /Escape, then Tab/.test(h.description || ''), JSON.stringify(h)) }
  const quick = p.locator('#laptop .reader [role=switch]', { hasText: 'Quick access' }), was = await quick.getAttribute('aria-checked')
  await press('laptop', 'Quick access')
  // Wait for the worker to publish the changed state before reading the accessibility tree.
  const expected = was === 'true' ? 'false' : 'true'
  await p.waitForFunction(() => !demo.all.laptop.pressed, null, { timeout: 15000 })
  const changed = await quick.getAttribute('aria-checked')
  check('a switch says its state, and that it changed', ['true', 'false'].includes(was) && changed === expected, `${was} to ${changed}`)
  if (cdp) { const h = await heard('switch', 'Quick access'); check('Chromium tells a reader that it is a switch, and how it stands', String(h?.checked) === await quick.getAttribute('aria-checked'), JSON.stringify(h)) }
  await press('laptop', 'Username'); await p.keyboard.type('ada'); await press('laptop', 'Generate password'); await press('laptop', /^Save$/); await until('phone', 'reader.example'); await p.waitForTimeout(500)
  if (cdp) { const { nodes } = await cdp.send('Accessibility.getFullAXTree'); check('no secret in Chromium\'s tree', !JSON.stringify(nodes).includes('"Read"')) ; check('the watch\'s box is not told', !nodes.some(n => !n.ignored && n.role?.value === 'textbox' && /watch/i.test(n.name?.value || ''))) }
  check('what arrives is told', /Phone: 1 entry/.test(await p.textContent('#news')), await p.textContent('#news'))
  await press('laptop', /^Add$/); await press('laptop', 'Login'); at = await where(); check('a form begins at its first part, not at a heading further down', !/One-time code/.test(at.name), at.name)
  await press('laptop', 'Site'); await p.keyboard.type('code.example'); await press('laptop', 'Username'); await p.keyboard.type('ada'); await press('laptop', 'Password'); await p.keyboard.type('Read-1!'); await p.waitForTimeout(400)
  check('of a secret field nothing is said but that', await find('laptop', /^Password$/).getAttribute('aria-description') === 'secret field')
  // The worker updates focus before the live region publishes its batched
  // announcement. An unrelated arrival on the phone cannot satisfy Tab.
  await p.waitForFunction(() => {
    const d = demo.all.laptop
    return document.activeElement === d.pen && d.pen.type === 'password' && d.focus && d.on === d.focus.id && !d.pressed
  }, null, { timeout: 15000 })
  const was8 = await p.textContent('#news')
  const prior = await p.evaluate(() => demo.all.laptop.focus.id.toString())
  await p.keyboard.press('Tab')
  await p.waitForFunction(([before, previous]) => {
    const d = demo.all.laptop, text = document.querySelector('#news').textContent
    return d.focus && d.on === d.focus.id && String(d.on) !== previous && text !== before && /, (button|field|switch|menu button|secret field)/.test(text)
  }, [was8, prior], { timeout: 15000 })
  const now8 = await p.textContent('#news')
  check('Tab in the app says where it came to', now8 !== was8 && /, (button|field|switch|menu button|secret field)/.test(now8), now8)
  await press('laptop', 'Enter setup key'); await press('laptop', 'Setup key'); await p.keyboard.type('JBSWY3DPEHPK3PXP'); await press('laptop', /^Add$/); await press('laptop', /^Save$/); await until('phone', 'code.example'); await press('laptop', 'code.example')
  await p.waitForTimeout(800); const text0 = await p.textContent('#laptop .reader'); await p.evaluate(() => { window.kept = [...document.querySelectorAll('#laptop .reader > *')] }); await p.waitForFunction(was => document.querySelector('#laptop .reader').textContent !== was, text0, { timeout: 15000 }).catch(() => {}); await p.waitForTimeout(1200) // The one thread may stand still after the first login (reports/web/demo.md).
  check('a code that ticks leaves every part where it was', await p.evaluate(() => { const n = document.querySelectorAll('#laptop .reader > *'); return kept.length === n.length && kept.every((e, i) => e === n[i]) }) && await p.textContent('#laptop .reader') !== text0)
  await press('laptop', 'Back')
  check('the place was never lost', !lost.length, lost.join(', '))
  await press('laptop', 'Search'); await p.keyboard.press('Escape'); await p.keyboard.press('Tab'); at = await where(); check('Escape, then Tab, leaves the laptop', !/laptop/.test(at.name) && !at.body, at.name)
  check('the steps say which are done', await p.locator('#dots li[aria-current=step]').count() === 1 && /, done/.test(await p.textContent('#dots')))
}

const holdUp = (p, d) => p.click(`#${d} .under button`)
/// Two of the three open the vault; the third stays locked. `a` shows the code.
async function pair(t, a, b, name) {
  const { p, click, type, until, dev } = t
  for (const d of ['laptop', 'phone', 'phone2']) if (await dev(d, 'open')) { await click(d, 'Lock'); await until(d, 'locked | ') }
  await p.waitForTimeout(1300)
  await click(a, 'Unlock'); if (!(await dev(a, 'code'))) { await click(a, 'Vault name'); await type(name); await click(a, 'Unlock') }
  await p.waitForFunction(a => demo.all[a].code, a)
  await holdUp(p, b); await until(a, 'unlocked | '); await until(b, 'unlocked | ')
  const third = ['laptop', 'phone', 'phone2'].find(d => d !== a && d !== b)
  check(`${a} and ${b} open the vault, ${third} stays locked`, !(await dev(third, 'open')) && (await dev(a, 'entries')) === (await dev(b, 'entries')) && await dev(a, 'entries') > 0, `${await dev(a, 'entries')} entries`)
}
async function save(t, d, site) {
  const { click, type } = t
  await click(d, 'Add'); await click(d, 'Login'); await click(d, 'Site'); await type(site); await click(d, 'Username'); await type('ada'); await click(d, 'Password'); await type('Made-up 1!'); await click(d, 'Save')
  // "Password health" comes in above the logins when its job is done, and moves them down: a press aimed before that would miss its row.
  for (const end = Date.now() + 4000; Date.now() < end && !(await t.dev(d, 'text')).includes('Password health');) await t.p.waitForTimeout(60)
}

/// A vault made on three devices at once: laptop, Phone, and a phone that was added on the page.
async function three(t) {
  const { p, click, type, until, dev, shot } = t
  const requests = async () => (await p.evaluate(() => performance.getEntriesByType('resource').length))
  const before = await requests()
  if (!APP) check('Add a phone stands at the top, in the row and under the watch', await p.evaluate(() => ['morephone', 'ghost', 'more'].every(id => { const r = document.getElementById(id).getBoundingClientRect(); return r.width > 40 && r.bottom < innerHeight })))
  await p.click(APP ? '#morephone' : '#ghost'); await p.waitForFunction(() => demo.all.phone2?.said.screen === 'locked')
  check('Add a phone: a second one, with the app\'s first page', (await dev('phone2', 'text')).includes('Add vault') && await p.textContent('#more') === 'Remove Phone 2')
  await p.waitForTimeout(300); check('it is told', /Phone 2 is there/.test(await p.textContent('#news')), await p.textContent('#news'))
  check('all are whole in the window\'s width', await p.evaluate(() => [...document.querySelectorAll('.device:not([hidden])')].filter(d => d.checkVisibility()).every(d => { const r = d.getBoundingClientRect(); return r.width > 0 && r.left >= 0 && r.right <= innerWidth })))
  await click('laptop', 'Add vault'); await click('laptop', 'This computer and two phones'); await click('laptop', 'Continue')
  await click('laptop', 'Vault name'); await type('Trio'); await click('laptop', 'Vault name again'); await type('Trio'); await click('laptop', 'Create vault')
  await until('laptop', 'setup2 | '); await p.waitForFunction(() => demo.all.laptop.code); await p.waitForSelector('#phone2 .under button'); await holdUp(p, 'phone')
  await until('laptop', 'setup3 | '); await p.waitForFunction(() => demo.all.laptop.code); await p.waitForTimeout(400)
  check('the phone that has joined is not asked again', await p.evaluate(() => !document.querySelector('#phone .under button')))
  await shot('second-code')
  const f = await p.locator('#phone2 .shell').boundingBox(), l = await p.locator('#laptop').boundingBox()
  await p.mouse.move(f.x + 4, f.y + 200); await p.mouse.down(); await p.mouse.move(l.x + l.width / 2, l.y + 200, { steps: 8 }); await p.mouse.up()
  for (const d of ['laptop', 'phone', 'phone2']) await until(d, 'unlocked | ', 30000)
  check('made on three devices at once, open on all', true)
  await until('laptop', 'Linked to Phone, Phone 2', 20000); await until('phone2', 'Linked to Laptop, Phone', 20000); check('each is linked to both others', true)
  await save(t, 'laptop', 'copper.example'); await until('phone', 'copper.example', 20000); await until('phone2', 'copper.example', 20000)
  check('a login of the laptop arrives on both phones', true)
  await save(t, 'phone2', 'delta.example'); await until('laptop', 'delta.example', 20000); await until('phone', 'delta.example', 20000)
  check('one of Phone 2 arrives on the others', true)
  await p.waitForTimeout(600); await shot('login-on-all')
  await pair(t, 'laptop', 'phone', 'Trio'); await pair(t, 'laptop', 'phone2', 'Trio'); await pair(t, 'phone', 'phone2', 'Trio'); await pair(t, 'phone2', 'laptop', 'Trio')
  // The vault's third part is lost with the phone; the two others go on.
  const gone = p.waitForFunction(() => document.getElementById('news').textContent.includes('Phone 2 is gone'), null, { timeout: 8000 }).then(() => true, () => false)
  await p.click('#morephone'); await p.waitForFunction(() => !demo.all.phone2)
  check('Remove: the phone is gone, and it is told', await gone && await p.evaluate(() => document.getElementById('phone2').hidden) && await p.textContent('#more') === 'Add a phone')
  await p.waitForFunction(() => !demo.all.laptop.said.nodes.some(n => /Linked to.*Phone 2/.test(n.text)), null, { timeout: 15000 }); check('the laptop no longer says it is linked to it', true)
  await click('laptop', 'Lock'); await until('laptop', 'locked | '); await p.waitForTimeout(1300)
  await click('laptop', 'Unlock'); if (!(await dev('laptop', 'code'))) { await click('laptop', 'Vault name'); await type('Trio'); await click('laptop', 'Unlock') }
  await p.waitForFunction(() => demo.all.laptop.code); await holdUp(p, 'phone'); await until('laptop', 'unlocked | '); check('the two that are left still open it', await dev('laptop', 'entries') === 2)
  await p.click('#morephone'); await p.waitForFunction(() => demo.all.phone2?.said.screen === 'locked')
  check('Add again: a new phone, which knows nothing of the vault', !(await dev('phone2', 'vault')) && (await dev('phone2', 'text')).includes('Add vault'))
  await p.click('#restart'); if (APP) { await p.click('#surely'); await p.waitForFunction(() => !demo.ready) } await p.waitForFunction(() => demo.ready && demo.all.phone.said.screen)
  check('Restart demo: one phone again', await p.evaluate(() => !demo.all.phone2 && document.getElementById('phone2').hidden))
  check('a phone more asks nothing of the network', await requests() === before, `${before} before and after`)
}

/// A vault on two devices gets its third, by Settings, from who has the buttons and the keyboard alone.
async function later(t) {
  const { p, click, type, until, dev, shot } = t
  await click('laptop', 'Add vault'); await click('laptop', 'This computer, a phone'); await click('laptop', 'Continue'); await click('laptop', 'Vault name'); await type('Duo'); await click('laptop', 'Vault name again'); await type('Duo'); await click('laptop', 'Create vault')
  await p.waitForFunction(() => demo.all.laptop.code); await holdUp(p, 'phone'); await until('phone', 'emergency key')
  for (const d of ['phone', 'laptop']) { await click(d, 'Saved on my other device'); await until(d, 'Nothing here yet') }
  await save(t, 'laptop', 'ember.example'); await until('phone', 'ember.example')
  await p.locator('#morephone').focus(); await p.keyboard.press('Enter'); await p.waitForFunction(() => demo.all.phone2?.said.screen === 'locked')
  check('added by the keyboard, and the focus stays on the button', await p.evaluate(() => document.activeElement.id === 'morephone'))
  await p.waitForTimeout(400)
  const names = await p.evaluate(() => [document.getElementById('phone2').getAttribute('aria-label'), document.querySelector('#phone2 .reader').getAttribute('aria-label'), document.querySelector('#phone2 input').getAttribute('aria-label')])
  check('its names, for a screen reader', names.join() === 'Phone 2,phone 2 screen,Keys for Phone 2' || /^Phone 2,phone 2 screen,.*phone 2$/.test(names.join()), names.join(' / '))
  await click('laptop', 'Settings'); await click('laptop', 'Devices and activity'); await click('laptop', 'Add device'); await click('laptop', 'Device. '); await until('laptop', 'Scan with your other device'); await p.waitForFunction(() => demo.all.laptop.code); await p.waitForTimeout(500)
  check('the phone of the vault is asked, not the new one', await p.evaluate(() => /old up to/.test(document.querySelector('#phone .under button')?.textContent) && !document.querySelector('#phone2 .under button')))
  await holdUp(p, 'phone'); await until('laptop', 'Now scan with the new device'); await p.waitForFunction(() => demo.all.laptop.code); await p.waitForTimeout(500)
  check('then the new one', await p.evaluate(() => !document.querySelector('#phone .under button') && !!document.querySelector('#phone2 .under button'))); await shot('new-device')
  await holdUp(p, 'phone2'); for (const d of ['laptop', 'phone', 'phone2']) await until(d, 'unlocked | ', 30000)
  check('the third device has the vault and its login', await dev('phone2', 'entries') === 1)
  await until('phone2', 'Linked to', 20000); await save(t, 'phone', 'fjord.example'); await until('phone2', 'fjord.example', 20000); await until('laptop', 'fjord.example', 20000); check('a new login arrives on both others', true)
  await pair(t, 'laptop', 'phone', 'Duo'); await pair(t, 'laptop', 'phone2', 'Duo'); await pair(t, 'phone2', 'phone', 'Duo')
  // Phone 2 is lost, and a new one takes its place.
  await p.click('#morephone'); await p.waitForFunction(() => !demo.all.phone2); await p.click('#morephone'); await p.waitForFunction(() => demo.all.phone2?.said.screen === 'locked')
  await click('phone', 'Lock'); await until('phone', 'locked | '); await p.waitForTimeout(1300); await click('laptop', 'Unlock'); if (!(await dev('laptop', 'code'))) { await click('laptop', 'Vault name'); await type('Duo'); await click('laptop', 'Unlock') }
  await p.waitForFunction(() => demo.all.laptop.code); await holdUp(p, 'phone'); await until('laptop', 'unlocked | ')
  await click('laptop', 'Settings'); await click('laptop', 'Devices and activity'); await click('laptop', 'Add device'); await until('laptop', 'Replaces a lost device'); await click('laptop', 'Device. '); await p.waitForTimeout(800); console.log('     replace:', (await dev('laptop', 'text')).slice(0, 400))
  if (!(await dev('laptop', 'code'))) await click('laptop', 'Phone 2')
  await p.waitForFunction(() => demo.all.laptop.code); await p.waitForSelector('#phone .under button'); await p.waitForTimeout(500); await holdUp(p, 'phone')
  await until('laptop', 'Now scan with the new device'); await p.waitForFunction(() => demo.all.laptop.code); await p.waitForSelector('#phone2 .under button'); await p.waitForTimeout(500); await holdUp(p, 'phone2')
  for (const d of ['laptop', 'phone', 'phone2']) await until(d, 'unlocked | ', 30000)
  check('a new phone takes the lost one\'s place, with both logins', await dev('phone2', 'entries') === 2)
}

/// The long one: a key hidden in a picture. The page and the app go on meanwhile.
async function picture(t) {
  const { p, click, until, dev, shot } = t
  await click('laptop', 'Add vault'); await click('laptop', 'This computer, a phone'); await click('laptop', 'Continue'); await click('laptop', 'Vault name'); await t.type('Pic'); await click('laptop', 'Vault name again'); await t.type('Pic'); await click('laptop', 'Create vault')
  await p.waitForFunction(() => demo.all.laptop.code); await p.click('#phone .under button'); await until('laptop', 'emergency key'); await click('laptop', 'Make key'); await click('laptop', 'Coast picture 2')
  await p.evaluate(() => { window.gap = 0; let l = performance.now(); setInterval(() => { const n = performance.now(); gap = Math.max(gap, n - l); l = n }, 10) })
  await p.waitForFunction(() => demo.all.laptop.hiding); await p.waitForTimeout(3000)
  // After a vault was made each device stands still once, for 2 to 3 seconds here (one call of the module; reports/web/demo.md). That is over first.
  await p.waitForTimeout(9000)
  const from = Date.now(), each = []
  for (let i = 0, was = await dev('laptop', 'frames'); i < 8; i++) { await p.waitForTimeout(1000); const now = await dev('laptop', 'frames'); each.push(now - was); was = now }
  check('the app draws its own progress meanwhile', [...each].sort((a, b) => a - b)[1] > 10, `frames in each second: ${each.join(' ')}`)
  await shot('hiding')
  await until('laptop', 'Check key', 110000); console.log('     hidden after', Math.round((Date.now() - from) / 1000) + 4, 's')
  check('the page never stood still', await p.evaluate(() => gap) < 300, `longest ${Math.round(await p.evaluate(() => gap))} ms`)
  await until('phone', 'Made on Laptop', 30000); check('the picture is on the phone too', true)
  console.log('     memory of the module', (await p.evaluate(() => demo.ask('info'))).memory >> 20, 'MiB')
  await shot('hidden')
}

/// The helpers make of a picture what the port's own `hide` makes on one thread, byte for byte.
const same = (gallery, seed) => async ({ p }) => {
  const r = await p.evaluate(async ([gallery, seed]) => {
    const v = document.querySelector('script[src]').src.split('?')[1], { gather, hide } = await import('./hiding.js?' + v), module = await WebAssembly.compileStreaming(fetch('hide.wasm?' + v))
    await gather(module)
    const key = () => Uint8Array.from({ length: 16 }, (_, i) => i * 37 + seed & 255), t0 = performance.now()
    const a = await hide({ gallery, w: 2048, h: 1536, rgba: null, secret: key() }, () => true), t1 = performance.now()
    const one = new Worker('helper.js?' + v, { type: 'module' }), ask = (call, args) => new Promise(r => { one.onmessage = e => r(e.data.value); one.postMessage({ n: 1, call, args }) })
    await ask('module', module); await ask('begin', { secret: key() })
    const t2 = performance.now(), src = await ask('picture', { gallery, w: 2048, h: 1536, rgba: null }), b = await ask('whole', src), t3 = performance.now(), x = new Uint8Array(a.rgba), y = new Uint8Array(b.rgba)
    let differ = Math.abs(x.length - y.length); for (let i = 0; i < x.length; i++) if (x[i] !== y[i]) differ++
    return { rung: a.rung, step: b.step, differ, many: Math.round(t1 - t0), one: Math.round(t3 - t2) }
  }, [gallery, seed])
  check(`gallery ${gallery}: the helpers' picture is the port's own`, r.differ === 0, `step ${r.rung} and ${r.step}, ${r.differ} bytes differ; ${r.many} ms by the helpers, ${r.one} ms on one thread`)
}

/// What is copied goes to the browser's clipboard, a secret for its 60 seconds.
async function clip(t) {
  const { p } = t
  for (let i = 0; i < 5; i++) { const was = await p.textContent('#title'); await p.click('#show'); await p.waitForFunction(x => document.getElementById('title').textContent !== x && !document.getElementById('show').disabled, was, { timeout: 30000 }) }
  await t.click('phone', 'amber.example'); await t.until('phone', 'Copy password'); await t.click('phone', 'Copy password')
  console.log('     the page says:', await p.waitForSelector('#phone .under .note').then(n => n.textContent()))
  const read = () => p.evaluate(() => navigator.clipboard.readText())
  const first = await read(); check('Copy password: on the clipboard', first.length > 7)
  await p.waitForTimeout(56000); check('there for its minute', await read() === first)
  await p.waitForTimeout(5000); check('gone after it', await read() === '')
}

async function guided(t) {
  const { p, shot } = t
  await shot('start')
  for (let i = 1; i <= 10; i++) {
    const was = await p.textContent('#title')
    await p.click('#show')
    await p.waitForFunction(x => (document.getElementById('title').textContent !== x && !document.getElementById('show').disabled) || document.getElementById('say').textContent.startsWith('That did not'), was, { timeout: 30000 })
    check(`step ${i}, "${was}", by Show me`, await p.textContent('#title') !== was)
    if ([2, 5, 8, 10].includes(i)) { await p.waitForTimeout(200); await shot('step-' + i) }
  }
  check('the path is done', await p.textContent('#count') === 'Done')
  if (t.phone) check('one device at a time', await p.evaluate(() => [...document.querySelectorAll('.device')].filter(d => d.offsetWidth).length) === 1)
}

const make = require('./vaults.cjs')({ check, save, holdUp }), round = require('./around.cjs')({ check, save, holdUp, APP })

;(async () => {
  const server = http.createServer((q, r) => { const f = process.env.WASM && q.url.startsWith('/demo.wasm') ? process.env.WASM : path.join(HERE, path.normalize(q.url.split('?')[0])); if ((!f.startsWith(HERE) && f !== process.env.WASM) || !fs.existsSync(f)) { r.statusCode = 404; return r.end() }; r.setHeader('content-type', TYPES[path.extname(f)] || 'text/plain'); r.end(fs.readFileSync(f)) })
  await new Promise(r => server.listen(0, '127.0.0.1', r))
  const base = process.env.BASE || 'http://127.0.0.1:' + server.address().port, NAME = process.env.BROWSER || 'chromium', browser = await playwright[NAME].launch({ executablePath: process.env.BROWSER_PATH || undefined, channel: process.env.CHANNEL || undefined })
  console.log(NAME, browser.version())
  const s = require('child_process').spawnSync('python3', [path.join(__dirname, 'stamp.py'), '--check'], { encoding: 'utf8' }); check('the page says which build it is', s.status === 0, s.stdout.trim())
  const wide = { viewport: { width: 1440, height: 900 }, deviceScaleFactor: 2 }
  const touch = { viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true, reducedMotion: 'reduce' }
  const chromium = NAME === 'chromium'
  const plain = { ...wide, deviceScaleFactor: 1, reducedMotion: 'reduce' }
  if (process.env.SAME) for (const x of process.env.SAME.split(',')) { const [g, s] = x.split(':').map(Number), c = await browser.newContext(), p = await c.newPage(); await p.goto(base + '/index.html'); await p.waitForFunction(() => window.demo?.ready); try { await same(g, s)({ p }) } catch (e) { check('the same', false, e.message) } await c.close() }
  const all = [
    () => visit(browser, base, 'watch', { ...wide, reducedMotion: 'reduce' }, byWatch),
    () => visit(browser, base, 'watch-keys', { ...wide, reducedMotion: 'reduce' }, byWatchKeys),
    () => visit(browser, base, 'hand', { ...wide, colorScheme: 'light' }, byHand),
    () => visit(browser, base, 'guide-dark', { ...wide, colorScheme: 'dark', reducedMotion: 'reduce' }, guided),
    () => visit(browser, base, 'reader', { ...wide, reducedMotion: 'reduce' }, byReader),
    () => visit(browser, base, 'three', { ...wide, colorScheme: 'light', reducedMotion: 'reduce' }, three),
    () => visit(browser, base, 'later', { ...wide, colorScheme: 'dark', reducedMotion: 'reduce' }, later),
    ...['laptop', 'phone'].flatMap(d => [['code', make.withCode], ['two', make.two], ['three', make.three]].map(([n, w]) => Object.assign(() => visit(browser, base, `${n}-${d}`, plain, w(d)), { called: `${n}-${d}` }))),
    ...Object.entries(round).filter(([n]) => n !== (APP ? 'again' : 'stays')).map(([n, w]) => Object.assign(() => visit(browser, base, n, { ...wide, deviceScaleFactor: 1, reducedMotion: 'reduce' }, w), { called: n })),
    ...NAME === 'firefox' ? [] : [() => visit(browser, base, 'guide-phone', touch, t => guided({ ...t, phone: true })),
    () => visit(browser, base, 'finger', touch, byFinger)],
  ]
  if (process.env.ONLY) {
    const names = process.env.ONLY.split(',')
    const matches = (x, n) => x.called ? x.called === n : String(x).includes(`'${n}'`)
    for (const name of names) check('selected visit exists', !!name && all.some(x => matches(x, name)), name)
    all.splice(0, all.length, ...all.filter(x => names.some(n => matches(x, n))))
  }
  // At most five at a time: each has a thread that computes, and this machine has four.
  const run = async (list, wide) => { const left = [...list]; await Promise.all(Array.from({ length: wide }, async () => { while (left.length) await left.shift()() })) }
  if (process.env.LONG !== 'only' && !process.env.SAME && process.env.KEYS !== 'only') await run(all, 5)
  // The long ones, a minute each, only when asked for: LONG=1, or LONG=only for these alone.
  if (process.env.LONG) await Promise.all([
    visit(browser, base, 'picture', { ...wide, reducedMotion: 'no-preference' }, picture),
    chromium && visit(browser, base, 'clipboard', { ...wide, reducedMotion: 'reduce', permissions: ['clipboard-read', 'clipboard-write'] }, clip),
  ])
  // A key in a picture is most of a minute of computing, and a vault on one device needs two of them: KEYS=1, or KEYS=only.
  const keys = ['laptop', 'phone'].flatMap(d => [['alone', make.alone], ['picture', make.withPicture]].map(([n, w]) => Object.assign(() => visit(browser, base, `${n}-${d}`, plain, w(d)), { called: `${n}-${d}` })))
  if (APP) keys.splice(0, keys.length, Object.assign(() => visit(browser, base, 'kept', { ...plain, acceptDownloads: true }, make.kept), { called: 'kept' }))
  if (process.env.KEYS) await run(process.env.WAYS ? keys.filter(x => process.env.WAYS.split(',').includes(x.called)) : keys, 2)
  await browser.close(); server.close()
  // What is drawn, not what the tree says (looks.cjs): of this very folder, whatever was asked for besides. Chromium's, for it is asked of the page's worker.
  if (!process.env.BASE && !process.env.BROWSER) { const r = require('child_process').spawnSync(process.execPath, [path.join(__dirname, 'looks.cjs'), HERE], { encoding: 'utf8', timeout: 110000 }); check('every text is drawn at its size and fits its place', r.status === 0, r.stdout.split('\n').filter(l => l.startsWith('FAIL')).join(' ').slice(0, 400)) }
  console.log(`${good} good, ${bad} bad`)
  process.exit(bad ? 1 : 0)
})()
