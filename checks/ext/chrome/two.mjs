// A device with two vaults and a person at the popup: put by run.py --two in the place of the sites' walk in the released sites.mjs, whose browser, popup and page it uses.
// The extension, the native host and the two vaults are real; the page is a site of the released catalogue.
async function twoVaults(b, server, app) {
  const v = SITES.find((x) => x.kind === "login" && x.layout === "classic" && x.twofa === "none" && x.scheme === "https" && !(x.extras || []).length && x.submit === "form");
  const at = `https://${v.host}:${server.ports.https}/login`, host = v.host, results = [];
  const check = (yes, what, got) => { results.push(!!yes); console.log(`  ${yes ? "ok  " : "FAIL"}  ${what}${yes ? "" : "  " + JSON.stringify(got)}`); };
  const vaults = (p) => p.is(`({ colour: document.body.dataset.vault || "", front: $('vaults').querySelector(':scope > svg')?.dataset.vault || "", other: $('vaults').querySelector('button svg')?.dataset.vault || "", shown: vis('vaults') })`);
  const open = async () => { const p = await openPopup(b); await p.waitFor("vis('vaults')", 3000); return p; };
  const front = () => app.app.ask({ do: "front" });
  const one = { host, username: "first-user", password: "First-vault-1" }, two = { host, username: "second-user", password: "Second-vault-2" };
  await app.twins([one], [two]);
  await b.site.goto(at);
  let p = await open(), x = await vaults(p);
  check(x.shown && x.front === "gold" && x.other === "teal" && x.colour === "gold", "both vaults at the top, the one in front in its colour", x);
  await p.click("get"); await p.waitFor("vis('account-page')");
  await sleep(500);
  check((await b.site.seen("user")).includes("first-user") && !(await b.site.seen("user")).includes("second-user"), "Get fills the login of the vault in front", await b.site.seen("user"));
  await p.close();
  // The other one, by a press on its logo.
  p = await open();
  const press = () => p.is("(() => { const o = $('vaults').querySelector('button'); return !!o && (o.click(), true); })()");
  await press();
  for (let i = 0; i < 60 && (await front()) !== "second"; i++) await sleep(50);
  check((await front()) === "second", "a press on the other logo brings that vault to the front in the app");
  await p.close(); p = await open(); x = await vaults(p);
  check(x.front === "teal" && x.other === "gold" && x.colour === "teal", "and in the popup", x);
  check(!(await p.is("document.body.textContent.includes('first-user')")), "nothing of the first vault's login is left in the popup");
  await p.close();
  await b.newTab(); await b.site.goto(at);
  p = await open(); await p.click("get"); await p.waitFor("vis('account-page')"); await sleep(500);
  const user = await b.site.seen("user");
  check(user.includes("second-user") && !user.includes("first-user"), "Get fills the second vault's login", user);
  // What the popup shows is of the second; the first comes to the front in the meantime: an edit is not done in either.
  check((await p.is("txt('account-page')")).includes("second-user"), "its page is open");
  const mark = (await b.harness.eval(`chrome.storage.session.get(null).then((all) => Object.entries(all).find(([k]) => k.startsWith("last:"))?.[1]?.mark)`));
  const said = await p.eval("chrome.runtime.sendMessage({ type: 'state' }).then((s) => s.vaults.map((v) => [v.mark, v.active]))");
  check(mark && said[0][0] === mark && said[0][1], "the login filled last is kept with the mark of its vault", { mark, said });
  const other = said[1][0];
  const back = await p.eval(`chrome.runtime.sendMessage({ type: "front", mark: ${JSON.stringify(other)} })`);
  for (let i = 0; i < 60 && (await front()) !== "first"; i++) await sleep(50);
  check(back.ok && (await front()) === "first", "the first in front again", back);
  const n = app.log.length, edit = await p.eval(`chrome.runtime.sendMessage({ type: "edit", username: "second-user", password: "x-1", on: ${JSON.stringify(host)}, mark: ${JSON.stringify(mark)} })`);
  check(edit.ok === false && edit.error === "gone", "an edit of the second vault's login is refused once the first is in front", edit);
  const bare = await p.eval(`chrome.runtime.sendMessage({ type: "edit", username: "first-user", password: "x-1", on: ${JSON.stringify(host)} })`);
  check(bare.ok === false && bare.error === "gone", "and one that names no vault", bare);
  await p.close(); p = await open();
  // A person at AutoFill's check holds the front.
  await app.app.ask({ do: "asking", on: true }); await press(); await sleep(700);
  check((await front()) === "first", "no change while AutoFill asks the person");
  await app.app.ask({ do: "asking", on: false });
  await p.close();
  // A list of several logins goes when the app brings the other vault to the front by itself, as soon as the extension hears of it.
  await app.twins([one, { host, username: "first-two", password: "First-vault-2" }], [two]); await b.newTab(); await b.site.goto(at);
  p = await open(); await p.click("get"); await p.waitFor("vis('list-page')", 8000); await sleep(700);
  const kept = () => b.harness.eval("chrome.storage.session.get('held').then((x) => x.held?.credentials?.length || 0)"), had = await kept();
  const there = (await p.eval("chrome.runtime.sendMessage({ type: 'state' }).then((s) => s.vaults.find((v) => !v.active)?.mark)"));
  await b.harness.eval(`new Promise((r) => chrome.runtime.sendNativeMessage(${JSON.stringify(process.env.VB_HOST)}, { type: "front", t: "front", mark: ${JSON.stringify(there)} }, r))`);
  for (let i = 0; i < 60 && await kept(); i++) await sleep(50);
  check(had === 2 && (await front()) === "second" && (await kept()) === 0, "several logins of the first vault, the second comes to the front in the app: the list is gone", [had, await front(), await kept()]);
  await p.close();
  const wrong = results.filter((r) => !r).length;
  console.log(`${results.length - wrong} of ${results.length} checks with two vaults`);
  return wrong;
}
