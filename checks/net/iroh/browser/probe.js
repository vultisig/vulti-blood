// Does a relay let a web page in? node probe.js PYTHON URL...: a page of another origin opens a WebSocket to each relay, once, and logs in with a key made for
// it: iroh://HOST[:PORT] (iroh-relay-v3 to v1), derp://HOST[:PORT] (tailcat's, DERP inside WebSocket messages). A plain ws: with "+plain" behind the scheme.
const { chromium } = require('playwright'), { spawn } = require('child_process'), http = require('http'), rl = require('readline'), path = require('path')
const [python, ...urls] = process.argv.slice(2)
;(async () => {
  const py = spawn(python, [path.join(__dirname, 'answer.py')], { stdio: ['pipe', 'pipe', 'inherit'] }), lines = rl.createInterface(py.stdout)
  const answer = q => new Promise(ok => { lines.once('line', ok); py.stdin.write(q + '\n') })
  const site = http.createServer((_, r) => r.end('<!doctype html><title>a page</title>')).listen(0, '127.0.0.1')
  await new Promise(ok => site.once('listening', ok))
  const by = process.env.HTTPS_PROXY
  const b = await chromium.launch({ proxy: by && !process.env.LOCAL ? { server: by, bypass: '127.0.0.1' } : undefined })
  const page = await (await b.newContext({ ignoreHTTPSErrors: !!process.env.LOCAL })).newPage()
  await page.exposeFunction('answer', answer)
  await page.goto(`http://127.0.0.1:${site.address().port}/`)
  let bad = 0
  for (const u of urls) {
    const [, kind, plain, host] = u.match(/^(iroh|derp)(\+plain)?:\/\/(.*)$/)
    const said = await page.evaluate(({ kind, plain, host }) => new Promise(done => {
      const hex = b => [...b].map(x => x.toString(16).padStart(2, '0')).join(''), un = s => Uint8Array.from(s.match(/../g), x => parseInt(x, 16))
      const w = new WebSocket(`${plain ? 'ws' : 'wss'}://${host}/${kind === 'iroh' ? 'relay' : 'derp'}`, kind === 'iroh' ? ['iroh-relay-v3', 'iroh-relay-v2', 'iroh-relay-v1'] : ['derp'])
      const t = performance.now(), log = [], end = (ok, why) => { log.push(why); w.close(); done({ ok, log: log.join(', '), ms: Math.round(performance.now() - t) }) }
      let rest = [], asked = false
      w.binaryType = 'arraybuffer'
      w.onopen = () => log.push(`open as ${w.protocol} for ${location.origin}`)
      w.onclose = e => end(false, `closed ${e.code} ${e.reason}`)
      setTimeout(() => end(false, 'nothing in 15 s'), 15000)
      w.onmessage = async e => {
        const m = new Uint8Array(e.data)
        if (kind === 'iroh') {
          if (m[0] === 0) { log.push('a challenge'); w.send(un(await answer(`iroh ${w.protocol} ${hex(m.slice(1))} ${plain ? 'http' : 'https'}://${host}/`))) }
          else end(m[0] === 2, m[0] === 2 ? 'let in' : `frame ${m[0]}: ${new TextDecoder().decode(m.slice(1, 80))}`)
          return
        }
        // DERP is a stream: a frame may lie across messages. A type, four bytes of length, the body.
        rest.push(...m)
        while (rest.length >= 5) {
          const n = ((rest[1] << 24) | (rest[2] << 16) | (rest[3] << 8) | rest[4]) >>> 0
          if (rest.length < 5 + n) return
          const [type, body] = [rest[0], Uint8Array.from(rest.slice(5, 5 + n))]
          rest = rest.slice(5 + n)
          if (type === 1 && !asked) { asked = true; log.push("the server's key"); w.send(un(await answer(`derp - ${hex(body.slice(8, 40))}`))) }
          else return end(type === 3, type === 3 ? 'let in' : `frame ${type}`)
        }
      }
    }), { kind, plain: !!plain, host })
    bad += !said.ok
    console.log(`${said.ok ? 'ok   ' : 'FAIL '} ${u}: ${said.log}; ${said.ms} ms`)
  }
  await b.close(); site.close(); py.stdin.end()
  process.exit(+(bad > 0))
})()
