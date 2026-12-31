// The home page's animation as a video: the app itself in headless Chromium, its phone, dark, in real time, then played faster.
//   node web-demo/record.cjs <folder with the built page> <out.mp4> [seconds, 180] [how much faster, 6] [light|dark] [words under it]
// Needs playwright, ffmpeg. The page: VB_PAGE of web-demo/build.sh, or web-demo/page.
const fs = require('fs'), http = require('http'), path = require('path'), os = require('os'), { execFileSync } = require('child_process'), { chromium } = require('playwright')
const [, , PAGE, OUT, SECONDS = '180', FASTER = '6', LOOK = 'dark', WORDS = 'Vulti home page, the first three minutes, six times as fast'] = process.argv
const TYPES = { '.js': 'text/javascript', '.wasm': 'application/wasm', '.html': 'text/html', '.css': 'text/css', '.json': 'application/json' }
;(async () => {
  const s = http.createServer((q, r) => { const f = path.join(PAGE, path.normalize(q.url.split('?')[0])); if (!fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.statusCode = 404; return r.end() } r.setHeader('content-type', TYPES[path.extname(f)] || 'application/octet-stream'); fs.createReadStream(f).pipe(r) })
  await new Promise(y => s.listen(0, '127.0.0.1', y))
  const b = await chromium.launch(), c = await b.newContext({ viewport: { width: 1500, height: 1000 }, deviceScaleFactor: 2, colorScheme: LOOK })
  const p = await c.newPage(); p.on('pageerror', e => console.log('page:', e.message))
  await p.goto(`http://127.0.0.1:${s.address().port}/index.html`); await p.waitForFunction(() => window.demo?.ready, null, { timeout: 60000 })
  const at = await p.locator('#phone .screen').boundingBox(), dir = fs.mkdtempSync(path.join(os.tmpdir(), 'sky-')), step = +FASTER / 30 * 1000, from = Date.now(), list = []
  console.log('phone', at, 'frames in', dir)
  for (let n = 0; Date.now() - from < SECONDS * 1000; n++) {
    const wait = from + n * step - Date.now(); if (wait > 0) await new Promise(y => setTimeout(y, wait))
    const f = path.join(dir, String(n).padStart(5, '0') + '.png'), t = Date.now() - from
    await p.screenshot({ path: f, clip: at }); list.push([f, t])
    while (from + (n + 1) * step < Date.now()) n++
  }
  await b.close(); s.close()
  const lines = list.map(([f, t], i) => `file '${f}'\nduration ${((i + 1 < list.length ? list[i + 1][1] : t + step) - t) / 1000 / FASTER}`).join('\n')
  fs.writeFileSync(path.join(dir, 'list.txt'), lines)
  const words = path.join(dir, 'words.txt'); fs.writeFileSync(words, WORDS)
  execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', path.join(dir, 'list.txt'), '-vf', `fps=30,scale=720:-2,pad=iw:ih+80:0:0:color=${LOOK === 'dark' ? 'black' : 'white'},drawtext=textfile=${words}:x=(w-tw)/2:y=h-54:fontsize=24:fontcolor=${LOOK === 'dark' ? 'white' : 'black'}`, '-c:v', 'libx264', '-crf', '23', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', OUT], { stdio: 'inherit' })
  console.log(OUT, fs.statSync(OUT).size, 'bytes,', list.length, 'pictures')
})()
