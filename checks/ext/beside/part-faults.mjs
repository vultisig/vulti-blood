// faults, odd, secrets, speed.
import { execFileSync, spawnSync } from "node:child_process"; import fs from "node:fs";
import { sleep, work, READY } from "./lib.mjs";
export default (c) => {
  const said = (p) => p.is("['notice', 'status', 'account-status', 'account-filled', 'cards-status'].map(txt).filter(Boolean).join(' | ')");
  const uncaught = async (b) => b.firefox ? b.cdp.script(`const t = Services.console.getMessageArray().map(String).filter((x) => x.includes("moz-extension://") && /JavaScript Error/.test(x)); Services.console.reset(); return t;`) : b.said.filter((x) => x[0] === "uncaught" && x[2] !== b.pageSession).map((x) => x[1]);
  const worker = async (b, name) => { if (b.firefox) return null; const w = (await b.cdp.send("Target.getTargets")).targetInfos.find((x) => x.type === "service_worker" && x.url.startsWith(b.base[name])); return w ? b.attach(w.targetId) : null; };
  const fills = async (b, name, t, at) => { await t.go(at); const p = await c.get(b, name, t); const v = await c.boxes(t); await p.close(); return v.u === `${name}-user` && v.p === c.secret(name); };
  return {
    faults: async () => {
      const heard = {}, MODES = ["die", "half", "garbage", "huge", "never", "slow", "no program"];
      for (const x of [c.released(), c.ours()]) {
        const [b, A] = await c.start([x]), name = x.name; let t = await b.page(c.S.at("plain")); const sh = `${A.dir}/${name}.sh`; heard[name] = {};
        for (const mode of MODES) {
          // A tab of its own each time, or the popup opens on the login filled before.
          await t.close(); t = await b.page(c.S.at("plain")); A.set(name, { mode: mode === "no program" ? "" : mode }); if (mode === "no program") fs.renameSync(sh, sh + ".gone");
          const from = Date.now(), p = await b.popup(name, t, { ready: false }); await p.wait(READY, 4000); const first = await said(p); await p.pressed("get");
          await p.wait("txt('notice') || txt('status') || txt('account-status') || txt('account-filled')", 12000); await sleep(150);
          heard[name][mode] = { first, then: await said(p), get: await p.is("vis('get') || vis('account-get')"), s: Math.round((Date.now() - from) / 1000) };
          // The program is killed while the popup waits for it.
          if (mode === "never") { for (const l of A.log(name)) try { process.kill(l.pid, "SIGKILL"); } catch {} await sleep(700); heard[name]["killed while it was asked"] = { first: "", then: await said(p), get: await p.is("vis('get') || vis('account-get')") }; }
          await p.close(); A.set(name, { mode: "" }); if (mode === "no program") fs.renameSync(sh + ".gone", sh);
          const v = await fills(b, name, t, c.S.at("plain")); c.check(v, `${name}, ${mode}: the app is there again and the next Get fills`, v);
        }
        // The page's own network is gone: what is loaded is filled all the same.
        await t.close(); t = await b.page(c.S.at("plain")); if (!b.firefox) await t.send("Network.enable"), await t.send("Network.emulateNetworkConditions", { offline: true, latency: 0, downloadThroughput: 0, uploadThroughput: 0 }); else await b.cdp.script("Services.io.offline = true;");
        const p = await c.get(b, name, t), v = await c.boxes(t); c.check(v.p === c.secret(name), `${name}: no network: the page that is there is filled`, v); await p.close(); if (!b.firefox) await t.send("Network.emulateNetworkConditions", { offline: false, latency: 0, downloadThroughput: -1, uploadThroughput: -1 }); else await b.cdp.script("Services.io.offline = false;");
        const e = await uncaught(b); c.check(!e.length, `${name}: no error that nobody caught`, e); b.end(); await sleep(200);
      }
      for (const m of Object.keys(heard.ours)) { const [r, o] = [heard.released[m], heard.ours[m]]; console.log(`     ${m}: "${o.first}" then "${o.then}"${o.s ? `, ${o.s} s` : ""}; released "${r.first}" then "${r.then}"${r.s ? `, ${r.s} s` : ""}`);
        c.check((o.first + o.then).length > 0 || m === "never", `${m}: something is said`, o); c.check(o.then === r.then && o.get === r.get, `${m}: as released`, [r, o]); }
      // A full disk under the profile.
      const at = `${work}/small`; fs.mkdirSync(at); if (spawnSync("mount", ["-t", "tmpfs", "-o", "size=160m", "tmpfs", at]).status) { console.log("     a full disk: NOT RUN, no small disk can be made here"); return; }
      try { for (const x of [c.released(), c.ours(), c.released(), c.ours()]) { const dir = `${at}/${x.name}`; fs.mkdirSync(dir, { recursive: true }); const [b, A] = await c.start([x], { dir }), t = await b.page(c.S.at("plain"));
        try { fs.writeFileSync(`${at}/full`, Buffer.alloc(170 << 20)); } catch {} const left = Number(execFileSync("df", ["--output=avail", at], { encoding: "utf8" }).split("\n")[1]);
        const v = await fills(b, x.name, t, c.S.at("plain")); c.check(left === 0 && v, `${x.name}: the profile's disk is full (${left} KB left): Get fills`, [left, v]); b.end(); await sleep(400); fs.rmSync(`${at}/full`, { force: true }); fs.rmSync(dir, { recursive: true, force: true }); } } finally { spawnSync("umount", ["-l", at]); }
    },
    odd: async () => {
      const x = c.ours({ edit: (m, to) => { if (c.broken) { const f = `${to}/popup.js`; fs.writeFileSync(f, fs.readFileSync(f, "utf8").replace("function showAccount(reply) {", "function showAccount(reply) { reply.totp.code.length;")); } } }), [b, A] = await c.start([x]), name = x.name; let r = c.seed * 7919; const pick = (a) => a[(r = (r * 48271) % 2147483647) % a.length];
      const t = await b.page(c.S.at("login")); b.pageSession = t.sessionId; const w = await worker(b, name); let pressed = 0, dead = 0; const errors = [];
      const all = "[...document.querySelectorAll('button, .row')].filter((e) => e.getClientRects().length && !e.disabled)", HOSTS = [["login", "/login"], ["two", "/login"], ["far", "/login"], ["none", "/signup"], ["login", "/code"], ["login", "/pay"]];
      for (let i = 0; i < c.n; i++) {
        A.set(name, { mode: "", seed: 0 }); const [h, p0] = pick(HOSTS); await t.go(c.S.at(h, p0)); A.set(name, { mode: "fuzz", seed: `${c.seed}/${i}`, locked: pick([true, false]), state: pick(["asking", "given", "declined", "ended"]) });
        const p = await b.popup(name, t, { ready: false }); await p.wait(READY, 1500);
        for (let k = 0; k < 6; k++) { const m = await p.eval(`${all}.length`).catch(() => -1); if (m < 1) break; await p.eval(`(${all}[${pick([...Array(m).keys()])}].click(), 1)`).catch(() => {}); pressed++; await sleep(60); }
        const e = await uncaught(b); if (e.length) { errors.push([i, e[0]]); b.said.length = 0; } const html = await p.eval("document.querySelectorAll('img[src=x], script:not([src])').length").catch(() => 0); if (html) c.check(false, `${i}: a reply became a part of the page`, html); await p.close();
        if (i % 25 === 24) { A.set(name, { mode: "", locked: false, state: "asking" }); const u = await b.page(), v = await fills(b, name, u, c.S.at("plain")); await u.close(); if (!v) { dead++; c.check(false, `after ${i + 1} odd ones a plain Get still fills`, i); } }
      }
      c.check(!errors.length, `${c.n} rounds of odd answers, seed ${c.seed}, ${pressed} presses: no error that nobody caught`, [errors.length, errors.slice(0, 6)]); c.check(!dead, `after each 25 a plain Get fills: ${Math.floor(c.n / 25)} of ${Math.floor(c.n / 25)}`); b.end();
      // Pages that would have the login although it is not theirs.
      const unlooked = (m, to) => { if (c.broken) { const f = `${to}/background.js`; fs.writeFileSync(f, fs.readFileSync(f, "utf8").replaceAll("location.hostname !== host ||", "false ||")); } };
      for (const y of c.broken ? [c.ours({ edit: unlooked })] : [c.released(), c.ours()]) { const [q, Q] = await c.start([y], { args: [] }), u = await q.page(c.S.at("plain")); let leaks = 0, tries = 0, there = 0;
        for (const wait of [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 60, 80, 120, 250]) for (const slow of ["", "slow"]) { tries++; await u.go(c.S.at("plain")); Q.set(y.name, { mode: slow }); const p = await q.popup(y.name, u); const go = p.press("get").catch(() => {}); await sleep(wait + (slow ? 1950 : 0)); await u.send("Page.navigate", { url: c.S.at("none").replace("none.vulti.test", "evil.other.test") }); await go; await sleep(slow ? 700 : 500); if (!(await u.until("location.hostname === 'evil.other.test' && document.readyState === 'complete'", 4000))) throw new Error("the other page did not come"); await sleep(200); const v = await c.boxes(u); there++; if (v.p || v.u) leaks++; await p.close(); }
        c.check(!leaks, `${y.name}: the page goes to another site while Get runs, ${there} times: nothing is filled there`, leaks); q.end(); await sleep(200); }
    },
    secrets: async () => {
      const seen = {};
      const MEMORY = "memory of the browser's processes, 5 s after the tab closed", all = { released: [], ours: [] };
      for (const x of [c.released(), c.ours(), c.ours(), c.released(), c.released(), c.ours()]) {
        const name = x.name, [b, A] = await c.start([x], c.firefox ? {} : { args: ["--js-flags=--expose-gc"] }), W = { password: c.secret(name), card: "4111111111111111", typed: `Typed-${name}-tangerine` }; let t = await b.page(c.S.at("login")); await worker(b, name);
        let p = await c.get(b, name, t); await sleep(200); await p.close(); await t.go(c.S.at("login", "/pay")); p = await b.popup(name, t); await p.wait("vis('fill-card')", 2000); await p.press("fill-card"); await sleep(400); await p.close();
        // In a tab of its own, or the popup opens on the login filled before.
        const first = t; t = await b.page(c.S.at("none")); await t.eval(`(() => { for (const [i, v] of [["u", "typed"], ["p", ${JSON.stringify(W.typed)}]]) { const e = document.getElementById(i); e.focus(); e.value = v; e.dispatchEvent(new Event("input", { bubbles: true })); e.dispatchEvent(new Event("change", { bubbles: true })); } document.querySelector("button").click(); })()`); await sleep(500); p = await b.popup(name, t); await p.wait("vis('pending')", 1500); await p.pressed("pending-dismiss"); await p.wait("!vis('pending')", 2000); await sleep(500); await p.close();
        const store = await b.harness[name].eval("(async () => ({ local: await chrome.storage.local.get(null), sync: await chrome.storage.sync?.get(null).catch(() => ({})), web: { ...localStorage }, dbs: (await indexedDB.databases()).length, session: await chrome.storage.session.get(null) }))()");
        const has = (o) => Object.entries(W).filter(([, v]) => JSON.stringify(o ?? {}).includes(v)).map(([k]) => k); const open = has(store.session);
        await t.close(); await first.close(); await sleep(1500); const after = has(await b.harness[name].eval("chrome.storage.session.get(null)"));
        const words = b.firefox ? await b.cdp.script("return Services.console.getMessageArray().map(String);") : b.said.map((q) => String(q[1]));
        const s = seen[name] = { "kept for good (local, sync, localStorage, IndexedDB)": [has(store.local), has(store.sync), has(store.web), store.dbs].flat().filter((q) => q).length, "session storage, tab open": open, "session storage, tab closed": after, "consoles": has(words) };
        await sleep(3000); const pids = execFileSync("sh", ["-c", `ps -eo pid,args | grep -F ${JSON.stringify(b.dir)} | grep -v grep | awk '{print $1}'; pgrep -P ${b.pid || 1} || true`], { encoding: "utf8" }).split(/\s+/).filter(Number);
        const MEM = `import sys,re\nw=[x.encode() for x in sys.argv[2:]]\nn=[0]*len(w)\nfor p in set(sys.argv[1].split(",")):\n  try:\n    m=open(f"/proc/{p}/mem","rb",0)\n    for l in open(f"/proc/{p}/maps"):\n      a,q=l.split()[:2]\n      if "rw" not in q: continue\n      s,e=[int(z,16) for z in a.split("-")]\n      if e-s>1<<30: continue\n      try: m.seek(s); d=m.read(e-s)\n      except (OSError,ValueError,OverflowError): continue\n      for i,z in enumerate(w): n[i]+=d.count(z)+d.count(z.decode().encode("utf-16-le"))\n  except OSError: pass\nprint(*n)`;
        const kids = new Set(pids); for (let k = 0; k < 4; k++) for (const q of [...kids]) for (const y of spawnSync("pgrep", ["-P", String(q)], { encoding: "utf8" }).stdout.split(/\s+/).filter(Number)) kids.add(y);
        s[MEMORY] = Object.fromEntries(execFileSync("python3", ["-I", "-c", MEM, [...kids].join(","), ...Object.values(W)], { encoding: "utf8" }).trim().split(" ").map((v, i) => [Object.keys(W)[i], Number(v)])); all[name].push(s[MEMORY]); if (process.env.VB_LOG) console.log(`       ${name}: open ${open} ${JSON.stringify(Object.keys(store.session))} ${JSON.stringify(s[MEMORY])}`);
        // As a person ends it, so that all is written that will be.
        if (b.proc) { b.proc.kill("SIGTERM"); await sleep(2500); } else { b.end(); await sleep(2500); }
        s["files of the profile"] = Object.entries(W).filter(([, v]) => [Buffer.from(v), Buffer.from(v, "utf16le"), Buffer.from(Buffer.from(v).toString("base64").slice(0, -4))].some((z) => spawnSync("python3", ["-I", "-c", `import os,sys\nz=bytes.fromhex(sys.argv[2])\nfor r,_,f in os.walk(sys.argv[1]):\n  for q in f:\n    p=os.path.join(r,q)\n    if os.path.isfile(p) and not os.path.islink(p) and z in open(p,"rb").read(): print(p); sys.exit(1)`, `${b.dir}`, z.toString("hex")]).status)).map(([k]) => k); b.end();
      }
      for (const n of ["released", "ours"]) seen[n][MEMORY] = Object.fromEntries(["password", "card", "typed"].map((k) => [k, all[n].map((q) => q[k]).sort((p, q) => p - q)]));
      const [R, O] = [seen.released, seen.ours]; for (const k of Object.keys(O)) console.log(`     ${k}: ours ${JSON.stringify(O[k])}, released ${JSON.stringify(R[k])}`);
      const K = Object.keys(O); c.check(O[K[0]] === 0, "nothing is kept for good"); c.check(!O["consoles"].length, "no secret in a console"); c.check(!O["session storage, tab closed"].length, "session storage: nothing of a tab that was closed", O["session storage, tab closed"]); c.check(!O["files of the profile"].length, "no secret in a file of the profile after the browser ended", O["files of the profile"]);
      c.check(JSON.stringify(O["session storage, tab open"]) === JSON.stringify(R["session storage, tab open"]), "session storage with the tab open: as released", [R, O]); for (const k of Object.keys(O[MEMORY])) c.check(O[MEMORY][k][0] <= R[MEMORY][k][2] + 5, `memory, ${k}: the copies left are in the range of the released one's (three runs each)`, [R[MEMORY][k], O[MEMORY][k]]);
    },
    speed: async () => {
      const ext = [c.released(), c.ours()], [b, A] = await c.start(ext), T = {}; const add = (k, n, v) => ((T[k] ||= {})[n] ||= []).push(v); const N = Math.max(10, Math.min(c.n, 40));
      for (let i = 0; i < N + 2; i++) for (const name of i % 2 ? ["ours", "released"] : ["released", "ours"]) {
        const t = await b.page(c.S.at("plain")); await t.eval(`(window.at = 0, addEventListener("input", (e) => { if (e.target.id === "p" && e.target.value) window.at = Date.now(); }, true), 1)`);
        const p = await b.popup(name, t, { ready: false }); if (!(await p.wait("vis('get') && !$('get').disabled && txt('get-label').includes('plain')"))) throw new Error("Get is not there"); const ready = Date.now(); const from = await p.is("($('get').click(), Date.now())"); const at = await t.until("window.at", 4000); if (!at) throw new Error("not filled"); await p.close(); await t.close(); if (i > 1) { add("the popup asked for until Get can be pressed", name, ready - p.at); add("Get pressed until the password is in the page", name, at - from); } }
      for (const [k, v] of Object.entries(T)) { const q = (n, p) => v[n].sort((x, y) => x - y)[Math.min(N - 1, Math.floor(p * N))]; console.log(`     ${k}: ours ${q("ours", .5)} ms in the middle, ${q("ours", .95)} at 95 %; released ${q("released", .5)}, ${q("released", .95)} (${N} each)`); c.check(q("ours", .5) <= q("released", .5) * 1.1 + 5, `${k}: no slower than released (a tenth and 5 ms are chance)`, [q("released", .5), q("ours", .5)]); }
      b.end();
    },
  };
};
