// A code that waits on the vault's other device, and a person at the popup: put by run.py --away in the place of the sites' walk in the released sites.mjs, as two.mjs is.
// Both devices are apps of ours with their own files; this browser's is locked. The page has no box to fill. For a while the app's socket is out of reach, as it is for
// a helper that macOS refuses at a full queue: a poll that fails then is no end of the ask.
async function away(b, server, app) {
  const v = SITES.find((x) => x.kind === "login" && x.layout === "classic" && x.twofa === "none" && x.scheme === "https" && !(x.extras || []).length && x.submit === "form");
  const host = v.host, at = `https://${host}:${server.ports.https}/login`, results = [], sock = `${app.folder}/browser.sock`;
  const check = (yes, what, got) => { results.push(!!yes); console.log(`  ${yes ? "ok  " : "FAIL"}  ${what}${yes ? "" : "  " + JSON.stringify(got)}`); };
  const person = async (what) => { const said = await app.app.ask({ do: "press", what }); if (said !== "done") throw new Error(`the other device: ${said}`); };
  const reach = (on) => fs.renameSync(on ? sock + ".away" : sock, on ? sock : sock + ".away");
  const asks = () => app.log.filter((m) => m.type === "used").length, says = (p) => p.is("[txt('account-status'), txt('code-text')].join(' | ')");
  const shows = (p, ms = 12000) => p.waitFor("/^\\d{3} \\d{3}$/.test(txt('code-text'))", ms);
  app.reset([{ host, username: "away-user", password: "Away-pass-1", secret: TOTP_SECRET, code: "elsewhere" }]); app.device.answer = "silent"; app.locked = true;
  await app.sync();
  await b.site.goto(at); await b.site.eval("document.body.innerHTML = '<p>Signed in</p>'");
  const get = async () => { const p = await openPopup(b); await p.click(await p.visible("account-get") ? "account-get" : "get"); await p.waitFor("/Asked/.test(txt('account-status'))", 15000); return p; };

  // The answer comes while no poll gets through.
  let p = await get();
  check((await says(p)).startsWith("Asked.") && await p.visible("account-page"), "Get: the code is asked of the other device", await says(p));
  reach(false); await sleep(1500); await person("Share"); await sleep(1500);
  check(!/start|closed/.test(await says(p)), "three seconds with no answer of the app: the popup still waits", await says(p));
  reach(true);
  check(await shows(p), "the app answers again: the code is in the popup", await says(p));
  check(!/start|closed/.test(await says(p)), "and nothing is said of the app", await says(p));
  await p.close();

  // The app stays away for long: that is said, in words that fit, and the ask goes on.
  await b.newTab(); await b.site.goto(at); await b.site.eval("document.body.innerHTML = '<p>Signed in</p>'");
  p = await get(); reach(false);
  // The ask that is held goes on over its open connection, twenty seconds at most; five that fail follow.
  check(await p.waitFor("/Vulti app closed/.test(txt('account-status'))", 35000), "an app that is gone: it is said, and not that it did not start", await says(p));
  reach(true); await person("Share");
  check(await shows(p), "and when it is back the code comes all the same", await says(p));
  await p.close();

  // The button: as long as the code is missing it asks, once; Fill alone comes with the code.
  await b.newTab(); await b.site.goto(at); await b.site.eval("document.body.innerHTML = '<p>Signed in</p>'");
  p = await get(); let n = asks();
  const button = async () => [await p.visible("account-get") && "Get", await p.visible("account-fill") && "Fill"].filter(Boolean).join();
  check(await button() === "Get", "while the code is on the other device the button is Get, not Fill", await button());
  await p.click("account-get"); await sleep(2500);
  check(asks() === n && (await says(p)).startsWith("Asked."), "a press while the ask waits makes no second one, and says that it waits", [asks() - n, await says(p)]);
  await p.close(); p = await openPopup(b); await p.waitFor("/Asked/.test(txt('account-status'))");
  check(await button() === "Get" && asks() === n, "the popup opened again: the same", [await button(), asks() - n]);
  await person("Decline"); await p.waitFor("/Declined/.test(txt('account-status'))");
  await p.click("account-get"); await p.waitFor("/Asked/.test(txt('account-status'))");
  check(asks() === n + 1, "declined, then pressed: one new ask", asks() - n);
  await person("Share");
  check(await shows(p) && await button() === "Fill", "its answer is in the popup, and the button is Fill", [await says(p), await button()]);
  await p.close();

  // Declined while no popup is open: the next one says so, once; the one that was closed while it waited has not told anybody.
  await b.newTab(); await b.site.goto(at); await b.site.eval("document.body.innerHTML = '<p>Signed in</p>'");
  p = await get(); await sleep(500); await p.close(); await sleep(500); await person("Decline"); await sleep(1500);
  p = await openPopup(b); check(await p.waitFor("/Declined/.test(txt('account-status'))", 3000), "declined with the popup closed: the next popup says so", await says(p));
  await sleep(300); await p.close(); p = await openPopup(b); await sleep(1500); check(!/Declined|Asked/.test(await says(p)), "and the one after it no more", await says(p));
  await p.close();

  // The answer is told, not asked for: from the other device's press to the page's box. No popup is open; the worker alone waits.
  const boxes = `(() => { document.body.innerHTML = '<form onsubmit="return false"><input name=user autocomplete=username><input type=password name=pass><input name=otp autocomplete=one-time-code maxlength=6></form>'; window.__in = 0; addEventListener("input", (e) => { if (e.target.name === "otp" && e.target.value) window.__in = Date.now(); }, true) })()`;
  const filled = async (ms = 5000) => { const end = Date.now() + ms; let t; while (!(t = await b.site.eval("window.__in")) && Date.now() < end) await sleep(20); return t; };
  const polls = () => app.log.filter((m) => m.type === "code-ask-status").length;
  const wait = async () => { await b.newTab(); await b.site.goto(at); await b.site.eval(boxes); await sleep(300); const q = await get(); await q.close(); };
  const took = [];
  for (let i = 0; i < 10; i++) {
    await wait(); await sleep(300 + Math.random() * 1200);
    await person("Ready"); const from = Date.now(); await person("Share"); const t = await filled(); took.push(t ? t - from : 99999); await sleep(900);
  }
  took.sort((x, y) => x - y);
  check(took[9] < 150, `from Share on the other device to the code in the page: ${took[5]} ms in the middle, ${took[9]} at worst, of ten`, took);
  await wait(); n = polls(); await sleep(10000);
  check(polls() - n <= 1, "ten seconds of waiting: no helper more than one is started for it", polls() - n);
  await person("Share"); await filled(); await sleep(900);
  // Longer than a browser lets a worker with nothing to do live.
  await wait(); await sleep(75000);
  await person("Ready"); let from = Date.now(); await person("Share"); let t = await filled();
  check(t && t - from < 1000, "after 75 seconds the code is still filled in at once", t && t - from);
  await sleep(900);
  if (b.cdp && !process.env.VB_NO_WORKER) {
    // The worker is stopped while it waits; what the page does next starts it, and it goes on.
    await wait();
    const worker = async () => (await b.cdp.send("Target.getTargets")).targetInfos.find((x) => x.type === "service_worker" && x.url.endsWith("/background.js"));
    const w = await worker();
    if (w) {
      await b.cdp.send("Target.closeTarget", { targetId: w.targetId }); await sleep(500);
      const gone = !(await worker());
      await b.site.eval("document.querySelector('[name=pass]').blur(); document.querySelector('[name=pass]').focus()"); await sleep(1500);
      from = Date.now(); await person("Share"); t = await filled();
      check(gone && t, "a worker that was stopped while it waited, and started by the page: the code is filled in", [gone, t && t - from]);
    }
  }
  // Several logins: the app keeps what it would send for a minute from the Get, and the list here lasts a minute from the last pick. An ask goes with each pick all the same.
  const more = { host, username: "away-two", password: "Away-pass-2", secret: TOTP_SECRET, code: "elsewhere" };
  app.reset([{ host, username: "away-user", password: "Away-pass-1", secret: TOTP_SECRET, code: "elsewhere" }, more]); app.device.answer = "silent"; app.locked = true; await app.sync();
  const list = async () => { const q = await openPopup(b); await q.click("get"); if (!(await q.waitFor("vis('list-page')", 15000))) throw new Error("no list: " + await says(q)); return q; };
  const pick = async (q, name) => { await q.clickRow("logins", name); await q.waitFor("txt('account-filled')", 15000); await sleep(300); return says(q); };
  const given = async (q, what) => { const s = await says(q); if (!s.startsWith("Asked.")) return check(false, what, s); await person("Share"); check(await shows(q, 4000) && await filled(2000), what, await says(q)); };
  const page = async () => { await b.newTab(); await b.site.goto(at); await b.site.eval(boxes); await sleep(200); };
  await page(); p = await list(); n = app.queries; await pick(p, "away-user"); await given(p, "two logins, one picked at once: its code is asked for, and comes"); check(app.queries === n, "with no second Get", app.queries - n);
  await page(); p = await list(); const got = Date.now(); await sleep(45000); await pick(p, "away-user"); await person("Decline"); await p.waitFor("/Declined/.test(txt('account-status'))"); await p.click("account-back"); await sleep(got + 63000 - Date.now());
  await b.site.eval("document.querySelectorAll('input').forEach((e) => (e.value = ''))"); await pick(p, "away-two"); await given(p, "the other one picked 63 s after the Get: its code is asked for, and comes"); await p.close();
  // The vault is locked, or unlocked, between the Get and the pick: the code is there, by this device or by the other one.
  const fresh = async () => { app.reset([{ host, username: "away-user", password: "Away-pass-1", secret: TOTP_SECRET, code: "elsewhere" }, more]); app.device.answer = "silent"; app.locked = true; await app.sync(); };
  const comes = async (q, what) => { let s = await says(q); for (let i = 0; i < 300 && !s.startsWith("Asked.") && !(await filled(50)); i++) { await sleep(50); s = await says(q); } if (s.startsWith("Asked.")) return given(q, `${what} (asked of the other device)`); check(/^\| \d{3} \d{3}$|\| \d{3} \d{3}$/.test(s) && await filled(1500), `${what} (given by this one)`, s); };
  for (const wait of [300, 4000, 58000]) {
    await fresh(); app.locked = false; await app.turn; await page(); p = await list(); await sleep(1000); if (await app.app.ask({ do: "lock" }) !== "done") throw new Error("lock"); await sleep(wait);
    await pick(p, "away-two"); await comes(p, `Get with the vault open, locked, picked ${wait / 1000} s later: the code is there`); await p.close();
  }
  for (const wait of [300, 4000]) {
    await fresh(); await page(); p = await list(); await sleep(700); app.locked = false; await app.turn; await sleep(wait);
    await pick(p, "away-two"); await comes(p, `Get with the vault locked, unlocked, picked ${wait / 1000} s later: the code is there`); await p.close();
  }
  await fresh();
  // The list of a Get goes when it is over, when its tab does, and when the vault it came from is locked. What is kept is looked at from a page of the extension's own.
  const kept = async () => { const h = await b.harness.eval("chrome.storage.session.get('held').then((x) => x.held ? x.held.credentials.length : 0)"); return h; };
  const gone = async (ms) => { const end = Date.now() + ms; while (await kept() && Date.now() < end) await sleep(50); return !(await kept()); };
  await page(); p = await list(); await p.close(); check(await kept() === 2, "several logins: the list is kept while the person picks", await kept());
  await sleep(50000); check(await kept() === 2, "after 50 s it is there", await kept()); check(await gone(13000), "after a minute it is gone, with no popup and nobody picking", await kept());
  await page(); p = await list(); await p.close(); await b.site.goto(at.replace("/login", "/")); await sleep(800); check(await kept() === 2, "another page of the site: it stays", await kept());
  await b.site.goto(`https://shop.vultipay.test:${server.ports.https}/`); check(await gone(3000), "the tab went to another site: gone", await kept());
  await page(); p = await list(); await p.close(); const tabs = b.site; b.site = null; await b.cdp.send("Target.closeTarget", { targetId: tabs.targetId }); check(await gone(3000), "the tab was closed: gone", await kept()); await b.newTab();
  if (b.cdp && !process.env.VB_NO_WORKER) {
    await page(); p = await list(); await p.close(); const w = (await b.cdp.send("Target.getTargets")).targetInfos.find((x) => x.type === "service_worker" && x.url.endsWith("/background.js"));
    if (w) { await b.cdp.send("Target.closeTarget", { targetId: w.targetId }); await sleep(62000); await page(); check(await gone(3000), "a worker that was stopped meanwhile: gone as it starts", await kept()); }
  }
  await fresh(); app.locked = false; await app.turn; await page(); p = await list(); await sleep(900); check(await kept() === 2, "the vault is open: the list is kept", await kept());
  if (await app.app.ask({ do: "lock" }) !== "done") throw new Error("lock"); check(await gone(2000), "it is locked: gone", await kept());
  await pick(p, "away-two"); await comes(p, "and a pick from it gets that login anew: the code is there"); await p.close(); await fresh();
  // The app is out of reach at the pick: nothing was asked, and the popup does not speak of the other device.
  await page(); p = await list(); await sleep(3500); reach(false); const no = await pick(p, "away-two"); reach(true); check(no && !/other device/.test(no), "the app is not there at the pick: the popup does not say that the other device was asked", no); await p.close();
  app.reset([{ host, username: "away-user", password: "Away-pass-1", secret: TOTP_SECRET, code: "elsewhere" }]); app.device.answer = "silent"; app.locked = true; await app.sync();

  // The vault is unlocked while the popup waits for the other device: the code is this device's to give then, and comes by itself.
  await b.newTab(); await b.site.goto(at); await b.site.eval(boxes); p = await get(); await sleep(700);
  from = Date.now(); app.locked = false; await app.turn;
  const shown = await shows(p, 5000); t = Date.now() - from;
  check(shown && t < 1000 && await filled(1000), `unlocked with the popup open: the code is in it and in the page, after ${t} ms`, [await says(p), t]);
  await p.close();
  const wrong = results.filter((r) => !r).length;
  console.log(`${results.length - wrong} of ${results.length} checks with a code on another device`);
  return wrong;
}
