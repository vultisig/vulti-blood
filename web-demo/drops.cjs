// Dropping on the page as a person does it, many times each: real files held over the browser (CDP's drag events), the shelf, and a phone
// taken in the hand. Counts what came of each.   PAGE=<folder> N=<times> node web-demo/drops.cjs [names, with commas]
const fs = require('fs'), os = require('os'), http = require('http'), path = require('path'), { chromium } = require('playwright')
const HERE = process.env.PAGE || path.join(__dirname, 'page'), N = +(process.env.N || 30), ONLY = process.argv[2]?.split(',')
const TYPES = { '.js': 'text/javascript', '.wasm': 'application/wasm', '.html': 'text/html', '.css': 'text/css' }
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'drops-')), text = path.join(tmp, 'note.txt'), KEY = path.join(tmp, 'Emergency code.png')
fs.writeFileSync(text, 'made up'); fs.mkdirSync(path.join(tmp, 'Papers')); fs.writeFileSync(path.join(tmp, 'Papers', 'one.txt'), '1'); fs.writeFileSync(path.join(tmp, 'Papers', 'two.txt'), '2')
let bad = 0
;(async () => {
  const server = http.createServer((q, r) => { const f = path.join(HERE, path.normalize(q.url.split('?')[0])); if (!fs.existsSync(f)) { r.statusCode = 404; return r.end() } r.setHeader('content-type', TYPES[path.extname(f)] || 'text/plain'); r.end(fs.readFileSync(f)) })
  await new Promise(r => server.listen(0, '127.0.0.1', r))
  const browser = await chromium.launch()
  async function page() {
    const p = await (await browser.newContext({ viewport: { width: 1440, height: 900 }, reducedMotion: 'reduce' })).newPage(), c = await p.context().newCDPSession(p)
    p.on('pageerror', e => console.log('     error on the page:', e.message))
    await p.goto(`http://127.0.0.1:${server.address().port}/index.html`); await p.waitForFunction(() => window.demo?.ready)
    const t = {
      p, said: d => p.evaluate(d => demo.all[d].said.screen + ' | ' + demo.all[d].said.nodes.map(n => n.text).filter(Boolean).join(' · '), d),
      async act(d, name, focus) {
        await p.waitForFunction(([d, name, f]) => demo.all[d].said.nodes.some(n => (f ? [0, 8, 72] : [7, 9, 12, 64, 65, 66, 69, 73]).includes(n.role) && !(n.flags & 8) && n.text.startsWith(name)), [d, name, focus], { timeout: 12000 }).catch(async () => { throw Error(`no "${name}" on ${d}: ${(await t.said(d)).slice(0, 200)}`) })
        await p.evaluate(async ([d, name, f]) => { const x = demo.all[d], l = x.said.nodes.filter(n => (f ? [0, 8, 72] : [7, 9, 12, 64, 65, 66, 69, 73]).includes(n.role) && !(n.flags & 8)); await x.act((l.find(n => n.text === name) || l.find(n => n.text.startsWith(name))).id, !!f) }, [d, name, focus]); await p.waitForTimeout(250)
      },
      async type(d, field, v) { await t.act(d, field, true); await p.evaluate(([d, v]) => demo.all[d].type(v), [d, v]); await p.waitForTimeout(120) },
      until: (d, re, most = 5000) => p.waitForFunction(([d, re]) => new RegExp(re).test(demo.all[d].said.screen + ' | ' + demo.all[d].said.nodes.map(n => n.text).join(' · ')), [d, re], { timeout: most }).then(() => true, () => false),
      async place(d, how = [.5, .5]) { const b = await p.locator(`#${d} ${how.frame ? '.shell' : '.screen'}`).boundingBox(); return how.frame ? [b.x + how.frame, b.y + b.height / 2] : [b.x + b.width * how[0], b.y + b.height * how[1]] },
      async drop(files, [x, y]) { const data = { items: [], files: [].concat(files), dragOperationsMask: 1 }; for (const type of ['dragEnter', 'dragOver', 'dragOver', 'drop']) { await c.send('Input.dispatchDragEvent', { type, x, y, data }); await p.waitForTimeout(25) } },
      async two() { for (let i = 0; i < 3; i++) { const w = await p.textContent('#title'); await p.click('#show'); await p.waitForFunction(x => document.getElementById('title').textContent !== x && !document.getElementById('show').disabled, w, { timeout: 30000 }) } },
      /// A key as a file: made by a set-up in the page, and written to the disk as a visitor has it.
      async key() {
        for (let i = 0; i < 2; i++) { const w = await p.textContent('#title'); await p.click('#show'); await p.waitForFunction(x => document.getElementById('title').textContent !== x && !document.getElementById('show').disabled, w, { timeout: 30000 }) }
        await t.act('laptop', 'QR code'); await t.type('laptop', 'Passphrase', 'three demo words'); await t.type('laptop', 'Repeat passphrase', 'three demo words'); await t.act('laptop', 'Make code'); const d = p.waitForEvent('download'); await t.act('laptop', 'Save to Files'); await (await d).saveAs(KEY)
      },
    }
    return t
  }
  /// `once(i)`: one try; true when it did what it should. `back`: to where it began.
  async function times(name, n, once, back = async () => {}) {
    let good = 0; const why = new Map()
    for (let i = 0; i < n; i++) { let r; try { r = await once(i) } catch (e) { r = e.message.slice(0, 120) } if (r === true) good++; else why.set(String(r), (why.get(String(r)) || 0) + 1); try { await back(i) } catch (e) { why.set('back: ' + e.message.slice(0, 160), 1); n = i + 1; break } }
    if (good < n) bad++
    console.log(`${good === n ? 'ok  ' : 'FAIL'} ${name}: ${good} of ${n}`, [...why].map(([k, v]) => `${v} x ${k}`).join('; '))
  }
  const all = {
    async list() {
      const t = await page(); await t.two(); const form = d => t.until(d, 'note\\.txt|Save')
      const more = n => t.p.waitForFunction(n => demo.all.laptop.entries === n + 2, n, { timeout: 6000 }).then(() => true, () => false)
      const close = d => async () => { if (await t.until(d, 'Cancel', 1500)) await t.act(d, 'Cancel') }
      for (const d of ['laptop', 'phone']) {
        await times(`a file on the open list, ${d}`, N, async () => { await t.drop(text, await t.place(d)); return await form(d) || 'nothing' }, close(d))
        const other = d === 'laptop' ? 'phone' : 'laptop'
        await times(`... and not on the other device`, 5, async () => { await t.drop(text, await t.place(d)); await form(d); return !/note\.txt/.test(await t.said(other)) || 'the other took it' }, close(d))
      }
      await times('on the phone\'s frame', N, async () => { await t.drop(text, await t.place('phone', { frame: 3 })); return await form('phone') || 'nothing' }, close('phone'))
      await times('20 points beside the phone', N, async () => { const b = await t.p.locator('#phone').boundingBox(); await t.drop(text, [b.x + b.width + 20, b.y + b.height / 2]); return await form('phone') || 'nothing' }, close('phone'))
      await times('two files at once: saved', 5, async i => { const n = await t.p.evaluate(() => demo.all.laptop.entries); await t.drop([text, KEY].filter(fs.existsSync).concat(path.join(tmp, 'Papers', 'one.txt')).slice(0, 2), await t.place('laptop')); return await more(n) || (await t.said('laptop')).slice(-300) })
      await times('a folder: its two files saved', 3, async () => { const n = await t.p.evaluate(() => demo.all.laptop.entries); await t.drop(path.join(tmp, 'Papers'), await t.place('laptop')); return await more(n) || (await t.said('laptop')).slice(-300) })
      await t.act('phone', 'Lock'); await t.until('phone', '^locked')
      await times('a file on the locked home of a vault', N, async () => { await t.p.waitForTimeout(300); const was = await t.said('phone'); await t.drop(text, await t.place('phone')); return await t.p.waitForFunction(w => { const s = demo.all.phone.said; return /They join|files? saved|Added|Unlock to add|Save/.test(s.nodes.map(n => n.text).join(' · ')) }, was, { timeout: 5000 }).then(() => true, () => 'nothing') }, async () => { if (/Cancel/.test(await t.said('phone'))) await t.act('phone', 'Cancel') })
    },
    async scan() {
      const t = await page(); await t.key()
      await t.p.click('#restart'); await t.p.waitForFunction(() => demo.ready && demo.all.phone.said.screen)
      await t.p.click('#morephone'); await t.p.waitForFunction(() => demo.all.phone2?.said.screen)
      for (const d of ['laptop', 'phone', 'phone2']) await times(`a key's picture on the Scan page, ${d}`, N, async () => { await t.act(d, 'Scan'); await t.until(d, '^scanning'); await t.drop(KEY, await t.place(d)); return await t.until(d, '^emergencyopen') || 'nothing' }, async () => { await t.act(d, 'Cancel'); await t.until(d, '^locked') })
      await times('... with the panel of Choose image open', N, async () => { await t.act('phone', 'Scan'); await t.act('phone', 'Choose image'); await t.p.waitForFunction(() => demo.all.phone.wants); await t.drop(KEY, await t.place('phone')); return await t.until('phone', '^emergencyopen') || 'nothing' }, async () => { await t.act('phone', 'Cancel'); await t.until('phone', '^locked') })
    },
    async shelf() {
      const t = await page(); await t.key(); for (const d of ['laptop', 'phone']) await t.p.evaluate(async d => { await demo.all[d].lock() }, d)
      await t.until('phone', '^locked')
      await times('a key from the shelf onto the locked phone', N, async () => {
        const li = t.p.locator('#shelf li').first(); await li.evaluate(e => scrollBy(0, e.getBoundingClientRect().bottom - innerHeight + 10)); await t.p.waitForTimeout(350)
        const a = await li.locator('.what').boundingBox(), b = await t.p.locator('#phone .screen').boundingBox()
        await t.p.mouse.move(a.x + 20, a.y + 10); await t.p.mouse.down(); await t.p.mouse.move(a.x + 40, a.y - 15, { steps: 4 }); await t.p.mouse.move(b.x + b.width / 2, b.y + b.height - 40, { steps: 6 }); await t.p.waitForTimeout(60); await t.p.mouse.up()
        return await t.until('phone', '^emergencyopen') || 'nothing'
      }, async () => { await t.act('phone', 'Cancel'); await t.until('phone', '^locked') })
    },
    async lift() {
      const t = await page(), begin = async () => { await t.act('laptop', 'Add vault'); await t.act('laptop', 'This computer, a phone'); await t.act('laptop', 'Continue'); await t.type('laptop', 'Vault name', 'Lift'); await t.type('laptop', 'Vault name again', 'Lift'); await t.act('laptop', 'Create vault'); await t.p.waitForFunction(() => demo.all.laptop.code && document.querySelector('#phone.lift, #phone .under button')) }
      const again = async () => { await t.p.click('#restart'); await t.p.waitForFunction(() => demo.ready && demo.all.phone.said.screen); await t.p.waitForTimeout(200) }
      for (const [name, how] of [['by its edge', { frame: 3 }], ['by its screen', [.5, .4]], ['by its name', null]]) await times(`the phone dragged onto the laptop's code ${name}`, Math.ceil(N / 3), async () => {
        await begin(); const [x, y] = how ? await t.place('phone', how) : await t.p.locator('#phone figcaption').boundingBox().then(b => [b.x + b.width / 2, b.y + 8]), l = await t.p.locator('#laptop').boundingBox()
        await t.p.mouse.move(x, y); await t.p.mouse.down(); await t.p.mouse.move(l.x + l.width * .6, l.y + l.height / 2, { steps: 10 }); await t.p.mouse.up(); return await t.until('phone', '^emergencyform', 8000) || 'nothing'
      }, again)
    },
    async early() {
      for (const [name, d] of [['right after load', 'phone'], ['right after Add a phone', 'phone2']]) await times(`a file ${name}`, 10, async () => {
        const t = await page(); try { if (d === 'phone2') { await t.p.click('#morephone'); await t.p.waitForFunction(() => demo.all.phone2?.said.screen) } await t.drop(text, await t.place(d)); return await t.until(d, 'Unlock to add the file') || 'nothing' } finally { await t.p.context().close() }
      })
    },
    async busy() {
      const t = await page(); for (let i = 0; i < 2; i++) { const w = await t.p.textContent('#title'); await t.p.click('#show'); await t.p.waitForFunction(x => document.getElementById('title').textContent !== x && !document.getElementById('show').disabled, w) }
      await t.act('phone', 'Saved on my other device'); await t.act('laptop', 'Make key'); await t.act('laptop', 'Coast picture 2'); await t.p.waitForFunction(() => demo.all.laptop.hiding)
      await times('a file on the phone\'s list while a key is hidden on the laptop', 15, async () => { await t.drop(text, await t.place('phone')); return await t.until('phone', 'note\\.txt', 8000) || 'nothing' }, async () => t.act('phone', 'Cancel'))
      console.log('     the key was still at work:', await t.p.evaluate(() => demo.all.laptop.hiding))
    },
  }
  await Promise.all(Object.entries(all).filter(([k]) => !ONLY || ONLY.includes(k)).map(async ([k, f]) => { try { await f() } catch (e) { bad++; console.log('FAIL', k, e.message.slice(0, 300)) } }))
  await browser.close(); server.close(); fs.rmSync(tmp, { recursive: true }); process.exit(bad ? 1 : 0)
})()
