// node fill.mjs chrome|edge EXTENSION      a login filled as a person has it filled: a page of this machine's own with a login form, the extension in the browser that is
// installed here, and its own `query` and `fill`, which the popup's button calls. The app and its helper answer. Says what is in the page's two fields by comparing
// alone: "username ok, password ok". Then the same for another name of this machine, for which there is no login.
import { spawn } from "node:child_process"; import http from "node:http"; import fs from "node:fs"; import os from "node:os"; import path from "node:path";
const [which, ext] = process.argv.slice(2), sleep = (ms) => new Promise((r) => setTimeout(r, ms)), PF = process.env.ProgramFiles, PF86 = process.env["ProgramFiles(x86)"], USER = "ada@mail.example", PASS = "Test-1!amber lamp";
// The extension fills and then presses the form's button: a page that went on would have two empty fields again.
const answer = (q, r) => { r.setHeader("content-type", "text/html"); r.end("<!doctype html><title>t</title><form onsubmit='return false'><input id=u name=username autocomplete=username><input id=p type=password name=password autocomplete=current-password><button>Sign in</button></form>"); };
const page = http.createServer(answer), v6 = http.createServer(answer); await new Promise((r) => page.listen(0, "127.0.0.1", r)); const port = page.address().port; await new Promise((r) => { v6.on("error", r); v6.listen(port, "::1", r); });
const exe = (which === "chrome" ? [PF, PF86].map((d) => path.join(d, "Google/Chrome/Application/chrome.exe")) : [PF86, PF].map((d) => path.join(d, "Microsoft/Edge/Application/msedge.exe"))).find((f) => fs.existsSync(f));
const child = spawn(exe, ["--headless=new", "--remote-debugging-pipe", "--enable-unsafe-extension-debugging", "--no-first-run", `--user-data-dir=${fs.mkdtempSync(path.join(os.tmpdir(), "p-"))}`, "about:blank"], { stdio: ["ignore", "ignore", "ignore", "pipe", "pipe"] });
const waits = new Map(); let n = 0, rest = "";
child.stdio[4].on("data", (d) => { rest += d; for (let i; (i = rest.indexOf("\0")) >= 0; rest = rest.slice(i + 1)) { const m = JSON.parse(rest.slice(0, i)); if (waits.has(m.id)) { waits.get(m.id)(m); waits.delete(m.id); } } });
const call = (method, params = {}, sessionId) => new Promise((ok, no) => { const id = ++n; waits.set(id, (m) => m.error ? no(new Error(`${method}: ${m.error.message}`)) : ok(m.result)); child.stdio[3].write(JSON.stringify({ id, method, params, sessionId }) + "\0"); });
const run = async (sessionId, expression) => { const r = await call("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true }, sessionId); if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description ?? "threw"); return r.result.value; };
const attach = async (targetId) => (await call("Target.attachToTarget", { targetId, flatten: true })).sessionId;
let code = 0;
try {
  const id = (await call("Extensions.loadUnpacked", { path: ext })).id;
  for (const host of ["localhost", "127.0.0.1"]) {
    const tab = await attach((await call("Target.createTarget", { url: `http://${host}:${port}/` })).targetId); await sleep(2000);
    // A person sees the form before they press: one that is not laid out yet has no field to fill.
    for (let i = 0; i < 120; i++) { if (await run(tab, `document.readyState === "complete" && (document.getElementById("p")?.getBoundingClientRect().width || 0) > 0`)) break; await sleep(250); } await sleep(1000);
    let worker; for (let i = 0; i < 20 && !worker; i++) { worker = (await call("Target.getTargets")).targetInfos.find((t) => t.type === "service_worker" && t.url.includes(id)); if (!worker) await sleep(500); }
    if (!worker) throw new Error("no worker of the extension's");
    const told = await run(await attach(worker.targetId), `(async () => { const [tab] = (await chrome.tabs.query({})).filter((t) => (t.url || "").startsWith("http://${host}:")); const q = await query(tab); if (!q.ok) return "refused: " + q.error; if (!q.credentials.length) return "no login"; const f = await fill(tab, q.host, q.credentials[0]); return q.credentials.length + " login, " + (!f.ok ? "not filled: " + f.error : f.filledUser && f.filledPassword ? "filled" : "no field was found"); })()`);
    let has; for (let i = 0; i < 80; i++) { has = await run(tab, `[document.getElementById("u").value, document.getElementById("p").value]`); if (has[1] || !told.includes("filled")) break; await sleep(250); }   // a slow machine: the page has them a moment later
    const is = (x, y) => x === y ? "ok" : x ? "WRONG" : "empty";
    console.log(`${host}: ${told}; username ${is(has[0], USER)}, password ${is(has[1], PASS)}`);
  }
} catch (e) { console.log(String(e)); code = 1; }
child.kill(); spawn("taskkill", ["/F", "/T", "/IM", which === "chrome" ? "chrome.exe" : "msedge.exe"], { stdio: "ignore" }).on("close", () => process.exit(code));
