// The Blood app in the place of flows/drivers/fakeapp.mjs: the same class for sites.mjs, but what it says comes from the real thing. The logins a site needs
// are put into a real vault (chrome_app.blood); the extension reaches it by Chromium's native messaging and the real vulti-native-host; an agent is a real
// client of the real vulti-mcp. What sites.mjs reads (`saved`, `edits`, `queries` ..) is written down from the messages on that way, and a save counts only
// when the vault has it.
import { spawn } from "node:child_process";
import fs from "node:fs";
import net from "node:net";
import os from "node:os";
import path from "node:path";
import readline from "node:readline";
import { CARD, TOTP_SECRET } from "../sites/catalog.mjs";

const BUILT = process.env.VB_BUILT, HOST = process.env.VB_HOST, ID = process.env.VB_ID;
const LOCKED = process.env.VB_LOCKED === "1";
const folders = new Map(), apps = new Map();

/** In place of what sites.mjs changes in background.js: the browser's own word of which program answers. */
export function installHost(profile, port) {
  const folder = folders.get(port), dir = path.join(profile, "NativeMessagingHosts"), run = path.join(folder, "host.sh");
  if (process.env.VB_DIRECT === "1") fs.writeFileSync(run, `#!/bin/sh\nVULTI_BROWSER_SOCKET='${folder}/browser.sock' exec '${folder}/bin/vulti-native-host' "$@"\n`, { mode: 0o755 });
  else fs.writeFileSync(run, `#!/bin/sh\nVULTI_BROWSER_SOCKET='${folder}/browser.sock' exec '${BUILT}/recorder' '${folder}/rec.sock' '${folder}/bin/vulti-native-host' "$@"\n`, { mode: 0o755 });
  fs.mkdirSync(dir, { recursive: true });
  // broken.sh: the host of another extension, and a helper that lies elsewhere than the app's.
  const breaks = process.env.VB_BREAK || "";
  if (breaks === "helper") { fs.cpSync(`${folder}/bin`, `${folder}/other`, { recursive: true }); fs.writeFileSync(run, fs.readFileSync(run, "utf8").replaceAll("/bin/vulti-native-host", "/other/vulti-native-host")); }
  fs.writeFileSync(path.join(dir, `${HOST}.json`), JSON.stringify({ name: HOST, description: "Vulti", path: run, type: "stdio", allowed_origins: [`chrome-extension://${breaks === "origin" ? ID.replace(/^./, "p") : ID}/`] }));
}

/** The same for Firefox: the app itself makes the add-on and the host's file, and this puts that file where Firefox looks. The add-on's folder. */
export async function firefoxAddon(ext, dir, port) {
  const folder = folders.get(port), run = path.join(folder, "host.sh"), to = path.join(dir, "made"), hosts = path.join(dir, "home/.mozilla/native-messaging-hosts");
  fs.writeFileSync(run, `#!/bin/sh\nVULTI_BROWSER_SOCKET='${folder}/browser.sock' exec '${BUILT}/recorder' '${folder}/rec.sock' '${folder}/bin/vulti-native-host' "$@"\n`, { mode: 0o755 });
  if (await apps.get(port).app.ask({ do: "addon", from: ext, to, helper: run }) !== "done") throw new Error("the Blood app did not make the add-on");
  fs.mkdirSync(hosts, { recursive: true });
  fs.copyFileSync(path.join(to, `${HOST}.json`), path.join(hosts, `${HOST}.json`));
  return path.join(to, "Vulti Extension (Firefox)");
}

/** A program that answers each line with one. */
class Lines {
  constructor(file, args, env) {
    this.p = spawn(file, args, { stdio: ["pipe", "pipe", "inherit"], env: { ...process.env, ...env } });
    this.waiting = []; this.last = Promise.resolve();
    readline.createInterface({ input: this.p.stdout }).on("line", (l) => this.waiting.shift()?.(l));
    this.p.on("exit", () => this.waiting.splice(0).forEach((f) => f("")));
  }
  next() { return new Promise((r) => this.waiting.push(r)); }
  ask(m) { const a = this.next(); this.p.stdin.write(JSON.stringify(m) + "\n"); return a; }
  end() { this.p.stdin.end(); }
}

export class FakeApp {
  constructor() { this.device = { answer: "send", asks: new Map() }; this.synced = ""; this.wrong = []; this.turn = Promise.resolve(); this.reset(); }
  reset(logins = []) {
    this.logins = logins.map((l) => ({ ...l }));
    Object.assign(this, { queries: 0, locked: undefined, log: [], saved: [], edits: [], codesAdded: [], generated: [], genAsks: [], genStyle: undefined, onQuery: null, agentReports: [], agentAfter: null, findable: [], qrOnPage: true, unlocked: false });
    this._agent = null; this.arming = null;
    // A new site is a new vault, also when its logins are the same.
    this.synced = "";
  }
  /** A script unlocks the vault: at once, and not when a message comes, for one that waits is told of it. */
  get locked() { return this._locked; }
  set locked(x) {
    this._locked = x;
    if (x !== false || !this.away || this.unlocked) return;
    this.unlocked = true;
    this.turn = this.turn.then(async () => { const said = await this.app.ask({ do: "unlock" }); if (said !== "done") this.wrong.push(`unlock: ${said}`); });
  }
  /** The site's login if its code is not this device's to give. */
  get away() { return this.logins.find((l) => l.code === "elsewhere" || l.code === "owner"); }
  get agent() { return this._agent; }
  set agent(a) { this._agent = a; this.arming = a ? this.arm(a) : null; }

  wanted() {
    const w = this.away;
    // A shared login is saved for the site itself here.
    if (w) return { do: "two", kind: w.code, host: w.code === "owner" ? w.host.split(".").slice(-2).join(".") : w.host, username: w.username, password: w.password, secret: w.secret, ...(this.logins.length > 1 && w.code === "elsewhere" ? { more: this.logins.filter((l) => l !== w).map((l) => ({ username: l.username, password: l.password, secret: l.secret })) } : {}) };
    const all = [...this.logins, ...(this.findable || []).map((l) => ({ ...l, host: l.site }))];
    const card = { holder: CARD.holder, number: CARD.number, expiry: CARD.expiry, cvv: CARD.cvv };
    return { do: "vault", locked: this.locked ?? LOCKED, card, logins: all.map((l) => ({ host: l.host, username: l.username, password: l.password, secret: l.code === "here" ? l.secret : "", digits: String(l.digits || 6), recent: !!l.recent, alone: this.locked ?? LOCKED })) };
  }
  /** One at a time: the vault is as the script has it before a message goes on. */
  sync() {
    return (this.turn = this.turn.then(async () => {
      const w = this.wanted(), t = JSON.stringify(w);
      if (t === this.synced) return;
      this.mcp?.end(); this.mcp = null;
      if (await this.app.ask(w) !== "done") throw new Error("the Blood app did not make the vault");
      this.synced = t;
    }));
  }
  /** A device with two vaults, for two.mjs. */
  async twins(first, second) {
    const l = (x) => ({ secret: "", digits: "6", recent: false, alone: true, ...x });
    this.reset(first); this.synced = "twins"; this.wanted = () => "twins"; this.synced = JSON.stringify("twins");
    if (await this.app.ask({ do: "vault", locked: true, card: null, logins: first.map(l), second: second.map(l) }) !== "done") throw new Error("the Blood app did not make the two");
  }
  async vaultHas(what, m) { return this.away || (this.locked ?? LOCKED) ? true : (await this.app.ask({ do: what, ...m })) === "yes"; }

  /** What an agent does: asks for access, which the person at the app gives, and then for a sign-in check. */
  async tool(name, args = {}) {
    if (!this.mcp) { this.mcp = new Lines(`${this.folder}/bin/vulti-mcp`, [], { VULTI_AGENT_SOCKET: `${this.folder}/agent.sock` }); this.calls = 0; await this.mcp.ask({ jsonrpc: "2.0", id: 0, method: "initialize", params: { protocolVersion: "2025-06-18" } }); }
    const r = JSON.parse(await this.mcp.ask({ jsonrpc: "2.0", id: ++this.calls, method: "tools/call", params: { name: `vulti_${name}`, arguments: args } }));
    this.heard = (this.heard || "") + JSON.stringify(r);
    if (r.result?.isError !== false) throw new Error(`vulti_${name}: ${r.result?.content?.[0]?.text || JSON.stringify(r.error)}`);
    return r.result.structuredContent;
  }
  async arm(a) {
    const l = this.logins.find((x) => x.host === a.host && x.username === a.username);
    if (l) l.password = a.current; else this.logins = [{ host: a.host, username: a.username, password: a.current }];
    await this.sync();
    const { logins } = await this.tool("request_access", { reason: "a test" });
    const got = await this.tool("check_signin", { login_id: logins.find((x) => x.username === a.username).login_id });
    this.rotation = got.rotation_id;
  }

  /** The person at the other device sees the question and does what the site's test says, a second and a half later. */
  other(id) {
    if (!id || this.device.answer === "silent") return;
    setTimeout(async () => {
      const said = await this.app.ask({ do: "press", what: this.device.answer === "send" ? "Share" : "Decline" });
      if (process.env.VB_LOG) console.log(`    the other device: ${said}`);
      if (said !== "done") this.wrong.push(`the other device: ${said}`);
    }, 1500);
  }

  async before(m) {
    this.log.push(m);
    if (m.type === "query") { this.queries++; if (this.onQuery) await this.onQuery(m); }
    if (this.arming) await this.arming;
    await this.sync();
    if (m.type === "generate") { this.genAsks.push(m.style || null); }
    if (m.type === "add-code") this.codesAdded.push({ host: m.host, username: m.username, images: (m.images || []).length, text: m.text });
    if (m.type === "agent-filled") this.filled(m);
    if (m.type === "add-code" && process.env.VB_PICTURES) (m.images || []).forEach((b, i) => fs.writeFileSync(`${process.env.VB_PICTURES}/${m.host}-${this.codesAdded.length}-${i}.png`, Buffer.from(b, "base64")));
  }
  /** As fakeapp.mjs keeps an agent's reports; whether the arm is over is the real app's word, by its next answer to a page. */
  filled(m) {
    const a = this._agent;
    if (!a || m.rotation !== a.rotation) return;
    if (a.state === "done" && m.filled.after_submit) { this.agentAfter = m.filled.after_submit; return; }
    if (a.state !== "filled") return;
    this.agentReports.push(m.filled);
    a.state = !m.filled.current_password && !m.filled.new_password_fields ? "armed" : "done";
  }
  async after(m, r) {
    // The kinds alone: no value is written anywhere.
    if (process.env.VB_LOG) console.log(`    ${new Date().toISOString().slice(17, 23)} ${m.type} -> ${Object.keys(r).join(" ")} ${m.type === "code-ask-status" ? r.state : ""}`);
    const same = (x) => x.host === m.host && x.username === m.username;
    if (m.type === "agent-fill" && r.fill) {
      if (this._agent?.state === "done") this.wrong.push("an arm that was over gave its password again");
      if (this._agent) { this._agent.rotation = r.fill.rotation; this._agent.state = "filled"; this.agentAfter = null; }
    }
    if (!r.ok) return;
    if (m.type === "used") this.other(r.codeId);
    if (m.type === "code-ask") this.other(r.id);
    if (m.type === "generate") { this.generated.push(r.password); this.genStyle = r.style; }
    if (m.type === "save") {
      if (!(await this.vaultHas("holds", { host: m.host, username: m.username, password: m.password }))) { this.wrong.push(`${m.host}: told "saved", and it is not in the vault`); return; }
      this.saved.push({ host: m.host, username: m.username, password: m.password, url: m.url });
      const l = this.logins.find(same);
      if (l) l.password = m.password; else this.logins.push({ host: m.host, username: m.username, password: m.password });
      this.synced = JSON.stringify(this.wanted());
    }
    if (m.type === "edit") {
      const name = m.new_username || m.username, l = this.logins.find(same);
      if (!(await this.vaultHas("holds", { host: m.host, username: name, password: m.password || l?.password || "" }))) { this.wrong.push(`${m.host}: told "edited", and it is not so in the vault`); return; }
      this.edits.push(m);
      if (l) { l.username = name; if (m.password) l.password = m.password; }
      this.synced = JSON.stringify(this.wanted());
    }
    if (m.type === "used" && m.on && r.added && !(await this.vaultHas("alternate", { host: m.host, username: m.username, site: m.on.split(".").slice(-2).join(".") }))) this.wrong.push(`${m.on}: told "added", and it is no alternate site`);
    if (m.type === "add-code" && !(await this.vaultHas("code", { host: m.host, username: r.username, secret: TOTP_SECRET }))) this.wrong.push(`${m.host}: told "saved", and the code is not in the vault`);
  }

  async listen() {
    // A socket's path has little room.
    this.folder = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), "vb-")));
    fs.cpSync(`${BUILT}/bin`, `${this.folder}/bin`, { recursive: true });
    this.app = new Lines(`${BUILT}/chrome-app`, [this.folder]);
    if (await this.app.next() !== "ready") throw new Error("the Blood app did not start");
    this.server = net.createServer((c) => {
      let b = Buffer.alloc(0), asked = null, turn = Promise.resolve();
      c.on("data", (d) => {
        b = Buffer.concat([b, d]);
        while (b.length >= 5 && b.length >= 5 + b.readUInt32LE(1)) {
          const n = b.readUInt32LE(1), mark = String.fromCharCode(b[0]), text = b.subarray(5, 5 + n).toString();
          b = b.subarray(5 + n);
          turn = turn.then(async () => {
            try { const x = JSON.parse(text); if (mark === "A") { asked = x; await this.before(x); } else await this.after(asked, x); } catch (e) { this.wrong.push(String(e.message || e)); }
            c.write("+");
          });
        }
      });
      c.on("error", () => {});
    });
    await new Promise((r) => this.server.listen(`${this.folder}/rec.sock`, r));
    const port = folders.size + 1;
    folders.set(port, this.folder); apps.set(port, this);
    return port;
  }
  close() {
    this.mcp?.end(); this.app?.end(); this.server?.close();
    if (/Correct-Horse|Wrong-Pass/.test(this.heard || "")) this.wrong.push("a password was in an answer to the agent");
    for (const w of this.wrong) console.log(`  WRONG ${w}`);
    if (this.wrong.length) globalThis.vbWrong = true;
    setTimeout(() => fs.rmSync(this.folder, { recursive: true, force: true }), 500);
  }
}
