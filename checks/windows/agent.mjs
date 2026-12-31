// node agent.mjs KEYS-PORT.EXE FOLDER      does what the app's text for an agent says, from an installed copy in FOLDER: the line for Claude Code in cmd and in PowerShell, with a
// `claude` that is no Claude, in the two shapes npm gives such a program, and writes down what reached it; then the helper it names is started as an MCP client does, with the app
// not open, and has to answer. For a machine with no other vault: the app opens by itself.
import { spawn, spawnSync } from 'node:child_process'
import { copyFileSync, existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
const [port, folder] = process.argv.slice(2), want = join(folder, 'vulti-mcp.exe'), t = mkdtempSync(join(tmpdir(), 'an agent ')); let good = 0, bad = 0
const is = (what, yes, saw = '') => { yes ? good++ : bad++; console.log(yes ? `ok   ${what}` : `FAIL ${what}: ${saw}`) }
const probe = join(folder, 'keys-port.exe'); copyFileSync(port, probe)
const said = spawnSync(probe, ['agent'], { encoding: 'utf8' }).stdout.replace(/\r/g, ''); rmSync(probe)
const text = n => (said.split(`=== ${n}\n`)[1] ?? '').split('\n=== ')[0]
const line = /Run this in a terminal: (.*)/.exec(text('Claude'))?.[1] ?? ''
is('the text has a line for a terminal', line.startsWith('claude mcp add '), said.slice(0, 300)); console.log(`      ${line}`)
const parsed = f => { try { return f() } catch (e) { return `${e}` } }
is('the line for Codex names the helper', parsed(() => JSON.parse(/^command = (.*)$/m.exec(text('Codex'))[1])) === want, text('Codex').slice(0, 300))
is('and so does the JSON', parsed(() => JSON.parse(/^\{.*\}$/m.exec(text('Other'))[0]).mcpServers.vulti.command) === want, text('Other').slice(0, 300))
writeFileSync(join(t, 'claude.mjs'), `import { writeFileSync } from 'node:fs'; writeFileSync(${JSON.stringify(join(t, 'args'))}, JSON.stringify(process.argv.slice(2)))`)
writeFileSync(join(t, 'claude.cmd'), '@node "%~dp0claude.mjs" %*\r\n'); writeFileSync(join(t, 'claude.ps1'), '& node "$PSScriptRoot/claude.mjs" $args\r\nexit $LASTEXITCODE\r\n')
const env = { ...process.env, PATH: `${t};${process.env.PATH ?? process.env.Path}` }; delete env.Path
const shell = (name, run) => {
    rmSync(join(t, 'args'), { force: true }); const r = run(), got = existsSync(join(t, 'args')) ? JSON.parse(readFileSync(join(t, 'args'), 'utf8')) : []
    // PowerShell keeps a lone -- to itself before a script; `claude` needs none here.
    const whole = got.filter(x => x !== '--'); is(`in ${name} the line gives claude the helper, in one piece`, whole.length === 6 && whole.slice(0, 5).join(' ') === 'mcp add --scope user vulti' && whole[5] === want, `${JSON.stringify(got)} ${r.stderr ?? ''}`)
    return whole[5]
}
const helper = shell('cmd', () => spawnSync('cmd.exe', ['/d', '/s', '/c', `"${line}"`], { env, encoding: 'utf8', windowsVerbatimArguments: true }))
const coded = Buffer.from(line, 'utf16le').toString('base64')
for (const p of ['powershell', 'pwsh']) shell(p, () => spawnSync(p, ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', coded], { env, encoding: 'utf8' }))
if (helper && existsSync(helper)) {
    const c = spawn(helper, [], { stdio: ['pipe', 'pipe', 'inherit'] }); let out = ''; const lines = []; let come = () => {}
    c.stdout.on('data', d => { out += d; for (let i; (i = out.indexOf('\n')) >= 0; out = out.slice(i + 1)) { lines.push(out.slice(0, i)); come() } }); c.on('exit', () => come())
    const ask = async (m, s) => { c.stdin.write(JSON.stringify(m) + '\n'); const end = Date.now() + s * 1000; while (!lines.length && c.exitCode === null && Date.now() < end) await new Promise(r => { come = r; setTimeout(r, 500) }); return parsed(() => JSON.parse(lines.shift() ?? 'null')) }
    const a = await ask({ jsonrpc: '2.0', id: 1, method: 'initialize', params: { protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'a test', version: '1' } } }, 90)
    is('the helper is started and answers, and opens the app for it', a?.result?.serverInfo?.name === 'vulti', JSON.stringify(a))
    c.stdin.write('{"jsonrpc":"2.0","method":"notifications/initialized"}\n')
    const l = await ask({ jsonrpc: '2.0', id: 2, method: 'tools/list' }, 30); is('and has tools for the agent', (l?.result?.tools ?? []).some(x => x.name?.startsWith('vulti_')), JSON.stringify(l)?.slice(0, 300))
    c.stdin.end(); await new Promise(r => { c.on('exit', r); setTimeout(r, 5000) }); if (c.exitCode === null) c.kill()
}
spawnSync('powershell', ['-NoProfile', '-Command', `Get-Process vulti,vulti-mcp -ErrorAction SilentlyContinue | Where-Object { $_.Path -like '${folder.replaceAll("'", "''")}\\*' } | Stop-Process -Force`])
rmSync(t, { recursive: true, force: true }); console.log(`${good} good, ${bad} bad`); process.exit(bad ? 1 : 0)
