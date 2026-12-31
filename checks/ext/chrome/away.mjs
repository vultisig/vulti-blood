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
  check(await p.waitFor("/Vulti app closed/.test(txt('account-status'))", 25000), "an app that is gone: it is said, and not that it did not start", await says(p));
  reach(true); await person("Share");
  check(await shows(p), "and when it is back the code comes all the same", await says(p));
  await p.close();
  const wrong = results.filter((r) => !r).length;
  console.log(`${results.length - wrong} of ${results.length} checks with a code on another device`);
  return wrong;
}
