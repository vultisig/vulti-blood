// Render the app's entire symbol table through real 48-byte IconInst records.
// Run with node and Playwright. This covers signs outside the guided visits.
const fs = require('fs'), path = require('path'), { chromium } = require('playwright')
const read = name => fs.readFileSync(path.join(__dirname, name), 'utf8')
const table = read('../blood/ui_app/screens/signs.blood')
const measured = [...table.matchAll(/^\s*\("([^"]+)", \[/gm)].map(m => m[1])
const count = Number(table.match(/const SIGNS: .*; (\d+)\] = \[/)?.[1])
if (!count || measured.length !== count || new Set(measured).size !== count) throw Error('Check symbol table format')
// The toolbar and menu labels and the launch animation also use symbols
// which have no measured Apple size in the shared table.
const names = new Set(measured)
for (const file of ['menus', 'list', 'factor']) {
  const src = read('../blood/ui_app/screens/' + file + '.blood')
  const selectors = src.match(/^fn (?:App\.)?\w+_symbol\(.*?\n}/gms)
  if (!selectors?.length) throw Error('No symbol selectors in ' + file)
  for (const fn of selectors) {
    for (const [, name] of fn.matchAll(/(?:=>|\{) "([a-z0-9.]+)"(?!\s*=>)/g)) names.add(name)
  }
}
const launch = read('../blood/ui_app/screens/d_sketch.blood').match(/^pub fn planets\(.*?\n}/ms)?.[0]
if (!launch) throw Error('No launch symbols')
for (const [, name] of launch.matchAll(/\("([a-z0-9.]+)",/g)) names.add(name)
for (const name of ['arrow.clockwise', 'plus.circle']) names.add(name)
;(async () => {
  const browser = await chromium.launch({ executablePath: process.env.BROWSER_PATH || undefined })
  try {
    const page = await browser.newPage()
    await page.evaluate(async ({ names, source }) => {
      const { drawFrame, missing } = await import(URL.createObjectURL(new Blob([source], { type: 'text/javascript' })))
      const ctx = new OffscreenCanvas(32, 32).getContext('2d', { willReadFrequently: true })
      const empty = new Uint8Array(0), icons = new Uint8Array(48), record = new DataView(icons.buffer)
      const f = { quads: empty, strokes: empty, images: empty, runs: empty, clips: empty, nIcons: 1, icons }
      new Float32Array(icons.buffer).set([4, 4, 24, 24])
      for (const name of names) {
        f.text = new TextEncoder().encode(name)
        record.setUint32(36, f.text.length, true)
        for (const size of [15, 24]) {
          record.setUint16(40, size * 64, true)
          for (const dark of [true, false]) {
            f.back = dark ? '#000' : '#fff'
            icons.fill(dark ? 255 : 0, 44, 47)
            icons[47] = 255
            drawFrame(ctx, f, 32, 32, 1, new Map())
            const pixels = ctx.getImageData(0, 0, 32, 32).data
            let ink = 0
            for (let i = 0; i < pixels.length; i += 4) {
              if (pixels[i + 3] > 64 && (pixels[i] > 127) === dark) ink++
            }
            if (ink < 8) throw Error('No visible drawing for ' + name)
          }
        }
      }
      if (missing.size) throw Error('Missing drawings for ' + [...missing].join(', '))
    }, { names: [...names], source: read('page/draw.js') })
    console.log('Passed', names.size, 'signs in both themes at 15 and 24 points')
  } finally { await browser.close() }
})().catch(e => { console.error(e); process.exitCode = 1 })
