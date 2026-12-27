// node browsers.mjs chrome|edge|firefox EXTENSION      loads the extension into the browser that is installed here, in a new profile, and opens a page of this
// machine's own with a password field, on which the extension asks the app (an "agent-fill"). Chrome and Edge by their debugging pipe, Firefox by geckodriver.
import { spawn } from "node:child_process"; import http from "node:http"; import fs from "node:fs"; import os from "node:os"; import path from "node:path";
const [which, ext] = process.argv.slice(2), sleep = (ms) => new Promise((r) => setTimeout(r, ms)), PF = process.env.ProgramFiles, PF86 = process.env["ProgramFiles(x86)"];
const page = http.createServer((q, r) => { r.setHeader("content-type", "text/html"); r.end("<!doctype html><title>t</title><form><input name=u autocomplete=username><input type=password name=p></form>"); });
await new Promise((r) => page.listen(0, "127.0.0.1", r)); const url = `http://localhost:${page.address().port}/`;
page.on("clientError", () => {}); const v6 = http.createServer(page.listeners("request")[0]); await new Promise((r) => { v6.on("error", r); v6.listen(page.address().port, "::1", r); });
const profile = fs.mkdtempSync(path.join(os.tmpdir(), "p-")); let child;
if (which === "firefox") {
  const port = 4567; child = spawn(path.join(process.env.GECKOWEBDRIVER ?? "", "geckodriver.exe"), ["--port", String(port)], { stdio: ["ignore", "inherit", "inherit"] });
  const call = async (p, b) => { const r = await fetch(`http://127.0.0.1:${port}${p}`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(b) }); const j = await r.json(); if (j.value?.error) { console.log(p, JSON.stringify(j.value).slice(0, 400)); throw new Error(j.value.error); } return j.value; };
  let s; for (let i = 0; i < 4 && !s; i++) { await sleep(3000); s = await call("/session", { capabilities: { alwaysMatch: { "moz:firefoxOptions": { args: ["-headless"], binary: path.join(PF, "Mozilla Firefox/firefox.exe") } } } }).catch((e) => { if (i > 2) throw e; }); }
  console.log("loaded", await call(`/session/${s.sessionId}/moz/addon/install`, { path: ext, temporary: true })); await call(`/session/${s.sessionId}/url`, { url });
} else {
  const exe = (which === "chrome" ? [PF, PF86].map((d) => path.join(d, "Google/Chrome/Application/chrome.exe")) : [PF86, PF].map((d) => path.join(d, "Microsoft/Edge/Application/msedge.exe"))).find((f) => fs.existsSync(f)); console.log(exe);
  child = spawn(exe, ["--headless=new", "--remote-debugging-pipe", "--enable-unsafe-extension-debugging", "--no-first-run", `--user-data-dir=${profile}`, "about:blank"], { stdio: ["ignore", "ignore", "ignore", "pipe", "pipe"] });
  const waits = new Map(); let n = 0, rest = "";
  child.stdio[4].on("data", (d) => { rest += d; for (let i; (i = rest.indexOf("\0")) >= 0; rest = rest.slice(i + 1)) { const m = JSON.parse(rest.slice(0, i)); if (waits.has(m.id)) { waits.get(m.id)(m); waits.delete(m.id); } } });
  const call = (method, params) => new Promise((ok, no) => { const id = ++n; waits.set(id, (m) => m.error ? no(new Error(`${method}: ${m.error.message}`)) : ok(m.result)); child.stdio[3].write(JSON.stringify({ id, method, params }) + "\0"); setTimeout(() => no(new Error(`${method}: no answer`)), 30000); });
  console.log("loaded", (await call("Extensions.loadUnpacked", { path: ext })).id); await call("Target.createTarget", { url });
}
await sleep(12000); child.kill(); spawn("taskkill", ["/F", "/T", "/IM", { chrome: "chrome.exe", edge: "msedge.exe", firefox: "firefox.exe" }[which]], { stdio: "ignore" }).on("close", () => process.exit(0));
