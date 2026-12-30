// One file in a ZIP, not compressed, and out of it again. The page that holds the app may hand a person only files of kinds it knows
// (demo.js, `hand`); the app's backup is of its own kind, so it goes in one of these, and is taken as it is or in this.
const enc = new TextEncoder(), dec = new TextDecoder()
const TABLE = Uint32Array.from({ length: 256 }, (_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xEDB88320 ^ n >>> 1 : n >>> 1; return n >>> 0 })
const crc = b => { let c = ~0; for (const x of b) c = TABLE[(c ^ x) & 255] ^ c >>> 8; return ~c >>> 0 }
/// `parts`: numbers of 2 or 4 bytes ([size, value]) and bytes.
function join(...parts) {
  const out = new Uint8Array(parts.reduce((n, p) => n + (p instanceof Uint8Array ? p.length : p[0]), 0)), v = new DataView(out.buffer)
  let at = 0
  for (const p of parts) if (p instanceof Uint8Array) { out.set(p, at); at += p.length } else { p[0] === 2 ? v.setUint16(at, p[1], true) : v.setUint32(at, p[1], true); at += p[0] }
  return out
}
export function zip(name, bytes, when = new Date()) {
  const b = new Uint8Array(bytes), n = enc.encode(name), sum = crc(b)
  const time = when.getHours() << 11 | when.getMinutes() << 5 | when.getSeconds() >> 1, day = when.getFullYear() - 1980 << 9 | when.getMonth() + 1 << 5 | when.getDate()
  // Version 2.0, names in UTF-8, stored.
  const both = [[2, 20], [2, 0x800], [2, 0], [2, time], [2, day], [4, sum], [4, b.length], [4, b.length], [2, n.length], [2, 0]]
  const local = join([4, 0x04034B50], ...both, n), central = join([4, 0x02014B50], [2, 20], ...both, [2, 0], [2, 0], [2, 0], [4, 0], [4, 0], n)
  return join(local, b, central, [4, 0x06054B50], [2, 0], [2, 0], [2, 1], [2, 1], [4, central.length], [4, local.length + b.length], [2, 0])
}
/// The one stored file of such a ZIP, or null: another kind, more than one file, packed by another program (then unpack it first), or damaged.
export function unzip(bytes) {
  const b = new Uint8Array(bytes), v = new DataView(b.buffer, b.byteOffset, b.byteLength)
  if (b.length < 98 || v.getUint32(0, true) !== 0x04034B50 || v.getUint16(8, true) !== 0 || v.getUint16(6, true) & 8) return null
  const n = v.getUint32(18, true), k = v.getUint16(26, true), at = 30 + k + v.getUint16(28, true), end = b.length - 22
  if (at + n > b.length || v.getUint32(end, true) !== 0x06054B50 || v.getUint16(end + 10, true) !== 1) return null
  const x = b.slice(at, at + n)
  return crc(x) === v.getUint32(14, true) ? { name: dec.decode(b.subarray(30, 30 + k)), bytes: x.buffer } : null
}
