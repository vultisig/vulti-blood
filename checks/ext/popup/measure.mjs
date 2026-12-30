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
  return 0;
}
