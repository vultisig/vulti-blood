// The host rules of blood/ext/boxes against the released ones: every pair of a list of hosts. node hosts.mjs <unchanged extension> <boxes.wasm>
import fs from "node:fs";
import path from "node:path";
const bg = fs.readFileSync(path.join(process.argv[2], "background.js"), "utf8"), w = new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync(process.argv[3]))).exports;
const from = (a, b) => { const i = bg.indexOf(a), j = bg.indexOf(b, i); if (i < 0 || j < 0) throw new Error(a); return bg.slice(i, j); };
const old = new Function(from("const lastTwo", "// Whether two hosts are one site") + from("const ONE_OWNER", "// The page a login was submitted on") + from("const CARD_PROVIDERS", "// In a frame of the tab's own site") + "return { mayShareSite, fillsTogether, cardProvider };")();
const put = (s) => { const b = new TextEncoder().encode(s), at = w.blood_alloc(b.length || 1, 8); new Uint8Array(w.memory.buffer, at, b.length).set(b); return [at, b.length]; };
const base = ["", ".", "..", "com", "localhost", "127.0.0.1", "[::1]", "apple.com", "idmsa.apple.com", "account.apple.com", "apple.com.", "notapple.com", "apple.com.evil.test", "xapple.com", ".apple.com", "bbc.co.uk", "www.bbc.co.uk", "account.bbc.co.uk", "a.gob.mx", "b.gob.mx", "example.com", "www.example.com", "example.com.", "www.example.com.", "example.com..", "example..com", "xn--bcher-kva.example",
  "js.stripe.com", "xjs.stripe.com", "js.stripe.com.evil.test", "jsxstripe.com", "assets.braintreegateway.com", "checkoutshopper-live.adyen.com", "checkoutshopper-test-au.adyen.com", "checkoutshopper-live-.adyen.com", "checkoutshopper-live-u1.adyen.com", "checkoutshopper-other.adyen.com", "js.checkout.com", "checkout-web-components.checkout.com", "web.squarecdn.com", "sandbox.web.squarecdn.com", "a.web.squarecdn.com", "www.paypal.com", "www.sandbox.paypal.com", "paypal.com", "provider.vultipay.test"];
let n = 0, bad = 0, yes = [0, 0, 0];
const same = (k, name, a, b, x, y) => { n++; if (y) yes[k]++; if (x !== y) { bad++; if (bad < 9) console.log("DIFFERENT", name, a, b, x, y); } };
for (const a of base) {
  const h = put(a), at = w.blood_alloc(64, 8), l = w.vx_provider(...h, at, 64);
  same(2, "provider", a, "", new TextDecoder().decode(new Uint8Array(w.memory.buffer, at, l)), old.cardProvider(a));
  for (const b of base) { const x = put(a), y = put(b); same(0, "may_share", a, b, w.vx_may_share(...x, ...y) === 1, old.mayShareSite(a, b)); same(1, "together", a, b, w.vx_together(...x, ...y) === 1, old.fillsTogether(a, b)); }
}
console.log(`${n} answers on ${base.length} hosts, ${bad} differences (yes: ${yes.join(", ")})`);
process.exit(bad ? 1 : 0);
