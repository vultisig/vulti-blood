// Run with node and Playwright. Render synthetic TriInst buffers in memory.
const fs = require('fs'), path = require('path'), { chromium } = require('playwright')
;(async () => {
  const browser = await chromium.launch({ executablePath: process.env.BROWSER_PATH || undefined })
  try {
    const page = await browser.newPage()
    await page.evaluate(async source => {
      const { drawFrame } = await import(URL.createObjectURL(new Blob([source], { type: 'text/javascript' })))
      const ctx = new OffscreenCanvas(16, 16).getContext('2d', { willReadFrequently: true })
      const empty = new Uint8Array(0)
      const f = { quads: empty, strokes: empty, images: empty, icons: empty, runs: empty, clips: new Uint8Array(32), nClips: 1 }
      const draw = () => drawFrame(ctx, f, 16, 16, 1, new Map())
      const pixel = (x, y, want) => {
        const got = [...ctx.getImageData(x, y, 1, 1).data].join(',')
        if (got !== want) throw Error('pixel ' + x + ',' + y + ' was ' + got + ', expected ' + want)
      }
      // A module predating vd_tris omits the plane.
      draw()
      pixel(2, 2, '0,0,0,0')
      new Float32Array(f.clips.buffer).set([0, 0, 5, 16])
      f.tris = new Uint8Array(64 * 3)
      const v = new DataView(f.tris.buffer)
      function tri(i, channel, clip, flags) {
        const at = i * 64
        new Float32Array(f.tris.buffer, at, 6).set([0, 0, 16, 0, 0, 16])
        for (const j of [24, 32, 40]) {
          v.setUint16(at + j + 2 * channel, 0x3c00, true)
          v.setUint16(at + j + 6, 0x3c00, true)
        }
        v.setUint32(at + 48, clip, true)
        v.setUint32(at + 52, flags, true)
      }
      tri(0, 0, 0, 4) // red, overlay, clipped
      tri(1, 1, 0xffffffff, 3 << 8) // green, higher band
      tri(2, 2, 0xffffffff, 0) // blue, first band
      f.nTris = 3
      draw()
      pixel(2, 2, '255,0,0,255')
      pixel(8, 2, '0,255,0,255')
      pixel(14, 14, '0,0,0,0')
      tri(0, 0, 2, 4) // invalid clip must draw nothing
      draw()
      pixel(2, 2, '0,255,0,255')
    }, fs.readFileSync(path.join(__dirname, 'page/draw.js'), 'utf8'))
    console.log('Passed legacy frame, triangle geometry, clipping, bands and overlay')
  } finally { await browser.close() }
})().catch(e => { console.error(e); process.exitCode = 1 })
