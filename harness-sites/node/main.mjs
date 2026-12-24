// A browser's reading of each text typed as an address: Node's URL parser,
// which follows the WHATWG URL standard. The host, or null. Text without an
// http(s) scheme is read as https; another scheme is not asked (field "n/a").
import { readFileSync, writeFileSync } from "node:fs";
const [, , cases, answers] = process.argv;
const b = readFileSync(cases);
const out = [];
for (let at = 0; at < b.length;) {
  const n = b.readUInt32LE(at);
  const s = b.toString("utf8", at + 4, at + 4 + n);
  at += 4 + n;
  const scheme = /^[\0- ]*([^\/?#]*?):\/\//.exec(s);
  const head = Buffer.alloc(4);
  if (scheme && !/^https?$/i.test(scheme[1])) {
    head.writeUInt32LE(0xfffffffe);
    out.push(head);
    continue;
  }
  let host = null;
  try {
    host = new URL(scheme ? s : "https://" + s.replace(/^[\0- ]+/, "")).hostname;
  } catch {}
  if (host === null) head.writeUInt32LE(0xffffffff);
  else head.writeUInt32LE(Buffer.byteLength(host));
  out.push(head);
  if (host) out.push(Buffer.from(host));
}
writeFileSync(answers, Buffer.concat(out));
