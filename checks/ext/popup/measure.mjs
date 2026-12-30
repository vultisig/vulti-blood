// The popup opened again and again: how long until it can be used. In the place of the sites' walk, as two.mjs (run.py --measure).
async function measure(b, server, app) {
  const v = SITES.find((x) => x.kind === "login" && x.layout === "classic" && x.twofa === "none" && x.scheme === "https" && !(x.extras || []).length), N = 40;
  app.reset(vaultFor(v)); await app.sync();
  await b.site.goto(`https://${v.host}:${server.ports.https}/login`);
  const all = [];
  for (let i = 0; i < N + 3; i++) {
    const at = Date.now(), p = await openPopup(b);
    await p.waitFor("globalThis.__ready", 3000);
    const r = await p.eval("({ from: performance.timeOrigin, told: __told, ready: __ready, get: !document.getElementById('actions').hidden && document.getElementById('get-label').textContent })");
    await p.close(); await sleep(150);
    if (!r.get.includes(v.host)) throw new Error("the popup is not usable: " + JSON.stringify(r));
    if (i >= 3) all.push({ click: r.from + r.ready - at, page: r.ready, after: r.ready - r.told });
  }
  const q = (k, p) => all.map((x) => x[k]).sort((x, y) => x - y)[Math.min(N - 1, Math.floor(p * N))].toFixed(1);
  for (const k of ["click", "page", "after"]) console.log(`MEASURE ${k}: median ${q(k, 0.5)} ms, 95 % ${q(k, 0.95)}`);
  // What the worker is asked: the popup's first question (is there a card's form here?), the same when the worker sleeps, and a login into the page, each from the question to the answer.
  const ask = (p, m) => p.eval(`(async () => { const at = performance.now(), r = await chrome.runtime.sendMessage({ on: ${JSON.stringify(v.host)}, ...${JSON.stringify(m)} }); return { ms: performance.now() - at, r }; })()`);
  const say = (name, l) => { l.sort((x, y) => x - y); console.log(`MEASURE ${name}: median ${l[l.length >> 1].toFixed(1)} ms, 95 % ${l[Math.floor(l.length * 0.95)].toFixed(1)}`); };
  const warm = [], cold = [], fill = [];
  let p = await openPopup(b);
  for (let i = 0; i < N + 3; i++) { const x = await ask(p, { type: "state" }); if (x.r.host !== v.host) throw new Error(JSON.stringify(x)); if (i >= 3) warm.push(x.ms); await sleep(30); }
  const awake = async () => (await b.cdp.send("Target.getTargets")).targetInfos.filter((t) => t.type === "service_worker");
  let again = 0;
  for (let i = 0; i < 25; i++) {
    const on = await awake();
    // Chromium ends a worker as any target; firefox.mjs has none in its list, and a call of its own.
    if (on.length) for (const t of on) await b.cdp.send("Target.closeTarget", { targetId: t.targetId }); else await b.cdp.send("ServiceWorker.stopAllWorkers");
    // Asked as soon as it is gone: the page's own script wakes it too.
    let gone = false;
    for (let k = 1; k < 200 && !gone; k++) { const now = await awake(); gone = !now.length; if (!gone) await sleep(10); if (!gone && k % 40 === 0) { again++; for (const t of now) await b.cdp.send("Target.closeTarget", { targetId: t.targetId }).catch(() => {}); } }
    if (!gone) throw new Error("the worker is still awake");
    const x = await ask(p, { type: "state" }); if (x.r.host !== v.host) throw new Error(JSON.stringify(x)); cold.push(x.ms); await sleep(300);
  }
  await p.close();
  for (let i = 0; i < 25; i++) {
    await b.site.goto(`https://${v.host}:${server.ports.https}/login`);
    p = await openPopup(b); await sleep(300);
    const x = await ask(p, { type: "fill" }); if (!x.r.filledPassword || !x.r.filledUser) throw new Error("not filled: " + JSON.stringify({ ...x.r, password: undefined }));
    fill.push(x.ms); await p.close(); await sleep(300);
  }
  if (again) console.log(`MEASURE the page woke the worker first ${again} times`);
  say("state", warm); say("state, asleep", cold); say("fill", fill);
  return 0;
}
