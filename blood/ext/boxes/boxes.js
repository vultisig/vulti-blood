// Which box is which, and which hosts belong together: the rules are Blood (boxes.wasm, blood/ext/boxes), the same source on every platform. A page function lists what a
// frame has (pageTable: no value of a box), the worker asks the rules, and another page function types into the boxes they named.
let bloodNow = null;
const blood = async () => (bloodNow ??= WebAssembly.instantiateStreaming(fetch("boxes.wasm")).then((r) => r.instance.exports, (e) => { bloodNow = null; throw e; }));
const bytes = (w, s) => { const b = new TextEncoder().encode(s), at = w.blood_alloc(b.length || 1, 8); new Uint8Array(w.memory.buffer, at, b.length).set(b); return [at, b.length]; };
async function plan(how, ask, table) {
  const w = await blood(), a = bytes(w, JSON.stringify(ask)), t = bytes(w, JSON.stringify(table));
  let room = 65536, at = w.blood_alloc(room, 8), n = w.vx_plan(how, ...a, ...t, at, room);
  if (n > room) { w.blood_free(at, room, 8); room = n; at = w.blood_alloc(room, 8); n = w.vx_plan(how, ...a, ...t, at, room); }
  const said = n < 0 ? null : JSON.parse(new TextDecoder().decode(new Uint8Array(w.memory.buffer, at, n)));
  for (const [p, l] of [a, t, [at, room]]) w.blood_free(p, l || 1, 8);
  if (!said) throw new Error("boxes: no plan");
  return said;
}
const ofHosts = (w, name, a, b) => { const x = bytes(w, a), y = bytes(w, b), r = w[name](...x, ...y) === 1; for (const [p, l] of [x, y]) w.blood_free(p, l || 1, 8); return r; };
// Two hosts of one site end in the same two names: any others are two sites, with no asking.
const mayShareSite = async (a, b) => ofHosts(await blood(), "vx_may_share", a || "", b || "");
// Whether a fill for one host may go to the other: the exact same host, or two hosts whose every host is known to have one owner (Apple's sign-in is a frame of
// idmsa.apple.com in account.apple.com). The page functions check the frame's host and https again as they fill.
const fillsTogether = async (a, b) => (a && a === b) || ofHosts(await blood(), "vx_together", a || "", b || "");
// The payment provider whose card frame that host is, or "" (docs/SPEC.md 6.24).
const cardProvider = async (host) => {
  const w = await blood(), h = bytes(w, host), at = w.blood_alloc(64, 8), n = w.vx_provider(...h, at, 64); // (the memory may grow in the call: looked at only after it)
  const s = new TextDecoder().decode(new Uint8Array(w.memory.buffer, at, n));
  w.blood_free(h[0], h[1] || 1, 8); w.blood_free(at, 64, 8);
  return s;
};

// Runs inside the page. Must be self-contained. How: 0 a sign-in, 1 a sign-in's next step, 2 a card, 3 a change of password. What the frame has, for the rules, or
// { moved }: it may not be filled. The boxes themselves are kept under `id`, in the extension's own world, for the function that fills them.
function pageTable(how, id, want) {
  if (how === 0 || how === 3) {
    // Checked again here, in the page that is about to be filled: it may have navigated since the worker's check.
    const local = location.hostname === "localhost" || location.hostname === "127.0.0.1";
    if (location.hostname !== want.host || !(location.protocol === "https:" || (location.protocol === "http:" && local))) return { moved: true };
  }
  const provider = how === 2 && want.providers.includes(location.hostname);
  if (how === 2 && (!want.hosts.includes(location.hostname) || location.protocol !== "https:")) return { moved: true };
  // In a sandbox: what the site itself does not trust (a user's upload, a preview), served from its host. Its address is the site's; its origin is not.
  if (how !== 1 && self.origin === "null") return { moved: true };
  // Only a provider's frame that the site itself put there: in the tab's page, or with nothing but the site and its provider above it. One inside another company's frame
  // (an ad) pays into that company's account. A browser that does not name the frames above: the tab's own page only.
  if (provider && window.parent !== window.top) {
    const above = [...(location.ancestorOrigins || [""])];
    if (!above.every((o) => { try { return want.hosts.includes(new URL(o).hostname); } catch { return false; } })) return { moved: true };
  }
  // A provider's frame too small to be read is not typed into.
  if (provider && (window.innerWidth < 40 || window.innerHeight < 12)) return { moved: true };
  const deep = (root, sel) => {
    const out = [...root.querySelectorAll(sel)];
    for (const el of root.querySelectorAll("*")) if (el.shadowRoot) out.push(...deep(el.shadowRoot, sel));
    return out;
  };
  const visible = (el) => {
    const r = el.getBoundingClientRect(), s = getComputedStyle(el);
    return r.width > 0 && r.height > 0 && s.visibility !== "hidden" && s.display !== "none";
  };
  const text = (s) => String(s).replace(/[\ud800-\udfff]/gu, "\ufffd");
  const nodes = [{ up: -1, out: -1 }], known = new Map([[document, 0]]);
  const node = (el) => {
    const way = [];
    for (let at = el; at && !known.has(at); at = at.parentNode || at.host || null) way.push(at);
    for (const at of way.reverse()) {
      known.set(at, nodes.length);
      nodes.push({ up: at.parentElement ? known.get(at.parentElement) : -1, out: known.get(at.parentNode || at.host) ?? -1 });
    }
    return known.get(el);
  };
  const tell = (el) => {
    const n = nodes[node(el)];
    if (n.said !== undefined) return n;
    const all = (el.textContent || "").trim(), one = all.replace(/\s+/g, " ");
    n.whole = all.length; n.len = one.length; n.said = one.length > 120 ? "" : text(one);
    return n;
  };
  const textish = 'input[type="text"], input[type="email"], input:not([type])', secret = 'input[type="password"]';
  const els = deep(document, [`${textish}, input[type="tel"], input[type="number"], ${secret}`, "input", "input, select, textarea", `${textish}, ${secret}`][how]).filter((el) => how !== 2 || el.type !== "hidden");
  const secrets = how === 0 || how === 3 ? els.map((el, i) => [el, i]).filter(([el]) => el.matches(secret)) : [];
  const old = (want.was || "").trim().toLowerCase();
  const boxes = els.map((el) => {
    const s = getComputedStyle(el), r = el.getBoundingClientRect();
    const b = { at: node(el), tag: ["INPUT", "SELECT"].indexOf(el.tagName), is: el.type, fills: text(el.autocomplete || ""), name: text(el.name), id: text(el.id), hint: text(el.placeholder || ""), aria: text(el.getAttribute("aria-label") || ""),
      digits: el.inputMode === "numeric" ? 1 : 0, most: el.maxLength ?? -1, form: el.form ? node(el.form) : -1, root: node(el.getRootNode()) };
    if (b.tag < 0) b.tag = 2;
    if (el.hasAttribute("type")) b.kind = text(el.getAttribute("type").toLowerCase());
    b.bits = (r.width > 0 && r.height > 0 && s.visibility !== "hidden" && s.display !== "none" ? 1 : 0) | (s.opacity !== "0" ? 2 : 0)
      | (!el.checkVisibility || el.checkVisibility({ opacityProperty: true, visibilityProperty: true }) ? 4 : 0) | (el.disabled ? 8 : 0) | (el.readOnly ? 16 : 0) | (el.value ? 0 : 32) | (old && el.value.trim().toLowerCase() === old ? 64 : 0);
    // A box the user can see: a page must not get the CVV and the name in boxes it hides while it shows one for the number. (A list may be drawn over by the page's own.)
    if (how === 2 && r.width >= 8 && r.height >= 8 && r.right + window.scrollX > 0 && r.bottom + window.scrollY > 0 && (b.bits & 6) === 6) b.bits |= 128;
    if (how >= 2) b.labels = text([...(el.labels || [])].map((l) => l.textContent).join(" "));
    if (how === 2) {
      b.title = text(el.title || ""); b.asks = text(el.getAttribute("autocomplete") || "");
      if (b.tag === 1) { b.options = [...el.options].map((o) => (o.value || o.text).trim()).filter(Boolean).map(text); b.counts = b.options.map((x) => (Number.isInteger(+x) && +x >= 0 ? +x : -1)); }
    }
    if (how === 0 && !el.matches(secret)) b.before = secrets.filter(([p]) => el.compareDocumentPosition(p) & Node.DOCUMENT_POSITION_FOLLOWING).map(([, i]) => i);
    return b;
  });
  // The words drawn round a box, where the rules read them.
  if (how === 3) for (const [el, i] of secrets) {
    const prev = el.previousElementSibling;
    if (prev && prev.tagName !== "INPUT" && !prev.querySelector("input")) boxes[i].beside = text(prev.textContent || "");
    let at = el.parentElement;
    for (let up = 0; at && up < 3 && at.querySelectorAll(secret).length === 1; up++, at = at.parentElement) if (tell(at).whole > 120) break;
  }
  if (how === 2) {
    const held = new Map();
    for (const el of els) for (let at = el.parentElement; at; at = at.parentElement) held.set(at, (held.get(at) || 0) + 1);
    for (const el of els) {
      if (!/^(text|tel|number|password)$/.test(el.type)) continue;
      let at = el;
      while (at.parentElement && held.get(at.parentElement) === 1) { at = at.parentElement; if (at.tagName === "FORM") tell(at); }
      if (at !== el) tell(at);
    }
  }
  let buttons = [];
  if (how === 0 && want.agent) {
    buttons = deep(document, 'button, input[type="submit"], input[type="button"], [role="button"]').map((el) => ({ at: node(el), bits: (visible(el) ? 1 : 0) | (el.matches('button, input[type="submit"], [role="button"]') ? 2 : 0) | 4,
      said: text(`${el.textContent || ""} ${el.value || ""} ${el.getAttribute("aria-label") || ""}`) }));
    for (const f of new Set(els.map((el) => el.form).filter(Boolean))) nodes[node(f)].named = text(`${f.id} ${f.getAttribute("name") || ""} ${f.getAttribute("class") || ""} ${f.getAttribute("action") || ""}`);
  }
  // For an agent's report of why nothing went in: perhaps the boxes are in a frame of another host.
  const frames = how === 0 || how === 3 ? deep(document, "iframe").filter(visible)
    .map((f) => { try { return new URL(f.src, location.href).hostname; } catch { return ""; } }).filter((h) => h && h !== location.hostname) : [];
  if (els.length) {
    const kept = (globalThis.vultiBoxes ??= new Map());
    kept.set(id, els);
    setTimeout(() => kept.delete(id), 10000);
  }
  return { table: { nodes, boxes, buttons }, frames, host: location.hostname, provider };
}

// Each frame of the target, what it has and what the rules say of it, then `then(result, plan, frame)`. As executeScript answers: [{ frameId, result }].
async function planned(target, how, want, ask, then) {
  const id = crypto.randomUUID();
  const runs = await chrome.scripting.executeScript({ target, func: pageTable, args: [how, id, want] });
  return Promise.all(runs.map(async (r) => {
    if (!r?.result || r.result.moved) return r;
    const type = async (func, ...args) => {
      const [x] = await chrome.scripting.executeScript({ target: { tabId: target.tabId, frameIds: [r.frameId] }, func, args: [id, ...args] });
      return x?.result || { moved: true };
    };
    return { frameId: r.frameId, result: await then(r.result, await plan(how, ask, r.result.table), type) };
  }));
}

// A login into the frames of the target that are on `host`. Boxes that hold a value are typed over, but with keepUser a user name's box is left as it is.
// codeOnly: the code's box alone. agent: an agent's armed sign-in fill, which is for a sign-in form only: a sign-up form (on the site's front page, say) gets nothing.
// submit: the form is sent then, when nothing is left for the user (typeLogin).
const loginIn = (target, [host, username, password, code, codeOnly = false, submit = false, keepUser = false, agent = false]) =>
  planned(target, 0, { host, agent }, { code: code.length, user: username.length, number: /^\d+$/.test(username), codeOnly, agent }, async (r, p, type) => {
    if (p.signUp) return { signUp: true };
    const found = p.user >= 0 || p.password >= 0 || p.code >= 0 || p.digits.length > 0;
    const x = found ? await type(typeLogin, host, username, password, code, submit, keepUser, p) : { filledUser: false, filledPassword: false, filledCode: false, submitted: false };
    return x.moved ? x : { ...x, found, frames: r.frames };
  });
const stepIn = (target) => planned(target, 1, {}, {}, (r, p) => p);
// `card` null: only says whether the frame has a card number's box. `providers`: the hosts among them that are a payment provider's: there a frame may hold one box only
// (the number in one frame, the expiry in the next), so each is filled for what it has.
const cardIn = (target, [hosts, card, providers = []]) => planned(target, 2, { hosts, providers }, {}, (r, p, type) =>
  !card ? { cardForm: p.has, host: r.host } : !p.has && !(r.provider && p.fields.length) ? { filled: [] } : type(typeCard, hosts, card, p.fields));
// A change-password form: the current password into its box, the new one into each new-password box (new and confirm). `username`: a new login's, for the sign-up form;
// `was`: an Edit changed the login's user name: the box that holds the old one takes the new.
const changeIn = (target, [host, current, next, username = "", was = ""]) =>
  planned(target, 3, { host, was }, { current: !!current, user: !!username, mail: username.includes("@"), edit: !!was }, async (r, p, type) => {
    const some = p.current.length || p.new.length || p.users.some(([, u]) => u >= 0);
    const x = some ? await type(typeChange, host, current, next, username, was, p) : { current: false, newFields: 0, user: false };
    return x.moved ? x : { ...x, found: p.secrets.length > 0, frames: r.frames };
  });

// Runs inside the page. Must be self-contained. Types a login into the boxes that the rules named (`plan`: their places among those kept under `id`), and presses the
// form's button with `submit`: only when nothing is left for the user: no empty box in the form (a CAPTCHA, a code Vulti does not have), no CAPTCHA widget still waiting
// to be solved, one password box at most.
function typeLogin(id, host, username, password, code, submit, keepUser, plan) {
  const els = globalThis.vultiBoxes?.get(id);
  globalThis.vultiBoxes?.delete(id);
  if (!els || location.hostname !== host || self.origin === "null") return { moved: true };
  const visible = (el) => {
    const r = el.getBoundingClientRect();
    const s = getComputedStyle(el);
    return r.width > 0 && r.height > 0 && s.visibility !== "hidden" && s.display !== "none";
  };
  const set = (el, value) => {
    const proto = Object.getPrototypeOf(el);
    const setter = Object.getOwnPropertyDescriptor(proto, "value")?.set;
    setter ? setter.call(el, value) : (el.value = value);
    el.dispatchEvent(new Event("input", { bubbles: true }));
    el.dispatchEvent(new Event("change", { bubbles: true }));
  };
  // Not one faded out, or under something hidden (where the browser can tell).
  const shown = (el) => getComputedStyle(el).opacity !== "0" && (!el.checkVisibility || el.checkVisibility({ opacityProperty: true, visibilityProperty: true }));
  const usable = (el) => visible(el) && shown(el) && !el.disabled && !el.readOnly;
  // Fields in the page and in its open shadow roots (web components).
  const deep = (root, sel) => {
    const out = [...root.querySelectorAll(sel)];
    for (const el of root.querySelectorAll("*")) if (el.shadowRoot) out.push(...deep(el.shadowRoot, sel));
    return out;
  };
  // Looked at a moment ago: one that the page took away or hid since is not typed into.
  const box = (i, type) => (i >= 0 && els[i].isConnected && usable(els[i]) && (!type || els[i].type === type) ? els[i] : null);
  let user = box(plan.user);
  const pw = box(plan.password, "password"), codeField = box(plan.code), codeBoxes = plan.digits.map((i) => box(i)).filter(Boolean);
  // A box left as it is that already holds this username counts as filled.
  let kept = false;
  if (keepUser && user && user.value) {
    kept = !!username && user.value.trim().toLowerCase() === username.trim().toLowerCase();
    user = null;
  }
  if (user && username) set(user, username);
  if (pw) set(pw, password);
  if (codeField) set(codeField, code);
  codeBoxes.forEach((el, i) => set(el, code[i]));
  // The last box filled is where Enter would be pressed.
  const last = codeBoxes.at(-1) || codeField || pw || (user && username ? user : null);
  let submitted = false;
@@SEND@@
  // What is reported filled is what holds the value now: a box that would
  // not take it is not counted.
  const holds = (el, v) => el.value === v || el.value.trim().toLowerCase() === v.trim().toLowerCase();
  return {
    filledUser: kept || !!(user && username && holds(user, username)), filledPassword: !!(pw && pw.value === password),
    filledCode: !!((codeField && codeField.value) || codeBoxes.some((el) => el.value)), submitted,
  };
}

// Runs inside the page. Must be self-contained. A card into the boxes that the rules named: number, expiry (whole, or month and year, text or a list), CVV and
// cardholder. Never submits.
function typeCard(id, hosts, card, named) {
  const els = globalThis.vultiBoxes?.get(id);
  globalThis.vultiBoxes?.delete(id);
  if (!els || !hosts.includes(location.hostname) || location.protocol !== "https:" || self.origin === "null") return { moved: true };
  const fields = named.map(([i, kind]) => ({ el: els[i], kind })).filter(({ el }) => el.isConnected && !el.disabled && !el.readOnly && el.getBoundingClientRect().width > 0);
@@CARD@@
}

// Runs inside the page. Must be self-contained.
function typeChange(id, host, current, next, username, was, plan) {
  const els = globalThis.vultiBoxes?.get(id);
  globalThis.vultiBoxes?.delete(id);
  if (!els || location.hostname !== host || self.origin === "null") return { moved: true };
  const set = (el, value) => {
    const proto = Object.getPrototypeOf(el);
    const setter = Object.getOwnPropertyDescriptor(proto, "value")?.set;
    setter ? setter.call(el, value) : (el.value = value);
    el.dispatchEvent(new Event("input", { bubbles: true }));
    el.dispatchEvent(new Event("change", { bubbles: true }));
  };
  const there = (i) => els[i].isConnected && !els[i].disabled && !els[i].readOnly && els[i].getBoundingClientRect().width > 0;
  let cur = plan.current.filter(there), neu = plan.new.filter(there);
  cur.forEach((i) => set(els[i], current));
  neu.forEach((i) => set(els[i], next));
  // Reported: the boxes that hold the value now.
  cur = cur.filter((i) => els[i].value === current);
  neu = neu.filter((i) => els[i].value === next);
  // The user name goes beside the new password; with an Edit beside whichever password there is.
  const by = neu[0] ?? (was ? cur[0] ?? plan.secrets[0] : undefined) ?? -1;
  const at = username && (was || (!current && neu.length)) ? plan.users.find(([p]) => p === by)?.[1] ?? -1 : -1;
  const user = at >= 0 && there(at);
  if (user) set(els[at], username);
  return { current: cur.length > 0, newFields: neu.length, user };
}
