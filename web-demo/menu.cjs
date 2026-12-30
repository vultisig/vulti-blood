// Run the browser's row-menu adapter with synthetic Blood menu records.
// No worker, WebAssembly file, user data or external page is needed.
const { strict: assert } = require('node:assert')
const fs = require('node:fs'), path = require('node:path')
const { chromium } = require('playwright')
const read = file => fs.readFileSync(path.join(__dirname, 'page', file))
async function main() {
  const browser = await chromium.launch({ executablePath: process.env.BROWSER_PATH })
  try {
    const p = await browser.newPage()
    await p.setContent('<div id="around"><select></select><ul></ul></div><div class="screen" style="width:320px;height:280px"><input></div>')
    await p.addStyleTag({ content: read('demo.css').toString() })
    await p.evaluate(async url => {
      const { around } = await import(url)
      const screen = document.querySelector('.screen')
      const commands = ['menu\t130\t250', 'line\t0\t-1\t0\tDisabled', 'line\t1\t-1\t1\tMove to']
      for (let i = 0; i < 30; i++) commands.push('line\t1\t' + i + '\t' + Number(i > 0 && i < 29) + '\tFolder ' + i)
      window.picks = []
      const phone = { screen, box: screen, width: 320, pen: screen.querySelector('input'), more: commands.join('\n'),
        pick: (...args) => window.picks.push(args) }
      const host = around({ all: () => ({ phone }), name: () => 'Phone', tell() {} })
      window.size = (w, h) => { screen.style.width = w + 'px'; screen.style.height = h + 'px'; host.draw() }
      host.draw()
    }, 'data:text/javascript;base64,' + read('around.js').toString('base64'))
    async function visible(name) {
      const where = await p.evaluate(() => {
        const b = document.activeElement, r = b.getBoundingClientRect()
        const clip = b.closest('.rowmenu').getBoundingClientRect(), screen = b.closest('.screen').getBoundingClientRect()
        return { name: b.textContent, inside: r.top >= Math.max(clip.top, screen.top) - 1 && r.bottom <= Math.min(clip.bottom, screen.bottom) + 1 }
      })
      assert.deepEqual(where, { name, inside: true })
    }
    await visible('Move to')
    await p.keyboard.press('Enter')
    await visible('Folder 1')
    await p.keyboard.press('End')
    await visible('Folder 28')
    await p.evaluate(() => window.size(240, 196))
    await visible('Folder 28')
    await p.keyboard.press('ArrowDown')
    await visible('Folder 1')
    await p.keyboard.press('ArrowUp')
    await visible('Folder 28')
    await p.evaluate(() => window.size(320, 280))
    await visible('Folder 28')
    await p.keyboard.press('Home')
    await visible('Folder 1')
    await p.keyboard.press('ArrowLeft')
    await visible('Move to')
    await p.keyboard.press('ArrowRight')
    await visible('Folder 1')
    await p.keyboard.press('Escape')
    await visible('Move to')
    assert.deepEqual(await p.evaluate(() => window.picks), [])
    await p.keyboard.press('Escape')
    assert.deepEqual(await p.evaluate(() => window.picks), [[-1, -1]])
    assert.equal(await p.evaluate(() => document.activeElement.tagName), 'INPUT')
    console.log('Long folder menu, disabled edges, parent focus and dismissal passed')
  } finally { await browser.close() }
}
main().catch(e => { console.error(e); process.exitCode = 1 })
