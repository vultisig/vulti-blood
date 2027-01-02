// node ask.mjs VULTI-NATIVE-HOST.EXE save|add-code HOST USERNAME|- PASSWORD|SECRET      one message as a browser sends it, and what came back. By Node, for PowerShell may
// put the mark of UTF-8 before the first byte of what it pipes, and the helper then ends without a word, as it should. Made-up logins alone.
import { spawnSync } from 'node:child_process'
const [helper, type, host, username, last] = process.argv.slice(2), m = type === 'save' ? { type, host, username, password: last } : { type, host, text: last }
const b = Buffer.from(JSON.stringify(m)), n = Buffer.alloc(4); n.writeUInt32LE(b.length)
const r = spawnSync(helper, [], { input: Buffer.concat([n, b]), timeout: 30000 }), o = r.stdout ?? Buffer.alloc(0)
console.log(o.length > 4 && o.readUInt32LE(0) === o.length - 4 ? o.subarray(4).toString() : `no answer: ${o.length} bytes, ended with ${r.status} ${r.error ?? ''} ${r.stderr ?? ''}`)
