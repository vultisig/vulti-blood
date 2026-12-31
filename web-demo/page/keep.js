// The app in a page (app.html): what its devices have on their disks, kept in this browser (IndexedDB) and nowhere else. Each is sealed with AES-GCM
// under a key that the browser made and gives to no script. THAT DOES NOT PROTECT IT FROM WHO COPIES THE BROWSER'S PROFILE: Chromium writes such a key
// in the open into the same files (the secure session read it there). Nor from who sits at this browser, nor from another script of this page's
// address. What it does: nothing of a vault lies there as plain text. The vaults' files are sealed by the app besides; the device's keys are not.
const NAME = 'vulti-blood-wasm', enc = new TextEncoder()
const done = r => new Promise((y, n) => { r.onsuccess = () => y(r.result); r.onerror = () => n(r.error); r.onblocked = () => n(Error('blocked')) })
const ended = t => new Promise((y, n) => { t.oncomplete = () => y(); t.onerror = t.onabort = () => n(t.error || Error('not written')) })

/// The store, or a reason why there is none.
export async function store() {
  const connect = () => { const r = indexedDB.open(NAME, 1); r.onupgradeneeded = () => { r.result.createObjectStore('key'); r.result.createObjectStore('disk') }; return done(r) }
  let db = await connect()
  // Asked for, not promised: without it a browser short of room may clear all of this.
  navigator.storage?.persist?.().catch(() => {})
  let key = await done(db.transaction('key').objectStore('key').get('disk'))
  if (!key) {
    key = await crypto.subtle.generateKey({ name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt'])
    const t = db.transaction('key', 'readwrite', { durability: 'strict' }); t.objectStore('key').put(key, 'disk'); await ended(t)
  }
  const alg = (iv, name) => ({ name: 'AES-GCM', iv, additionalData: enc.encode(name) })
  // What is or should be there, sealed; and the names of what the browser has not taken yet. Chromium was seen to delete the whole store when writes fail
  // on a disk with no byte left: then all of it is put there again, not the last write alone.
  const last = new Map(), owed = new Set()
  let line = Promise.resolve()
  const next = f => { const mine = line.then(f); line = mine.catch(() => {}); return mine }
  const change = async names => { const t = db.transaction('disk', 'readwrite', { durability: 'strict' }), s = t.objectStore('disk'); for (const n of names) last.has(n) ? s.put(last.get(n), n) : s.delete(n); await ended(t); for (const n of names) owed.delete(n) }
  const again = async () => {
    try { db.close() } catch {}
    db = await connect()
    const t = db.transaction(['key', 'disk']), [k, there] = await Promise.all([done(t.objectStore('key').get('disk')), done(t.objectStore('disk').getAllKeys())])
    if (!k) { const w = db.transaction('key', 'readwrite', { durability: 'strict' }); w.objectStore('key').put(key, 'disk'); await ended(w) }
    for (const n of last.keys()) if (!there.includes(n)) owed.add(n)
    await change([...owed])
  }
  const write = async name => { const behind = owed.size; owed.add(name); await (behind ? again() : change([name])) }
  return {
    names: () => done(db.transaction('disk').objectStore('disk').getAllKeys()),
    /// The bytes, or null where there are none. What cannot be opened is an error: it is not taken for an empty disk, and written over.
    async get(name) { const x = await done(db.transaction('disk').objectStore('disk').get(name)); if (!x) return null; const b = new Uint8Array(await crypto.subtle.decrypt(alg(x.iv, name), key, x.sealed)); last.set(name, x); return b },
    /// One after another, so that the last one asked for is the one that stays. `bytes` is wiped.
    put: (name, bytes) => next(async () => {
      const iv = crypto.getRandomValues(new Uint8Array(12)), sealed = await crypto.subtle.encrypt(alg(iv, name), key, bytes)
      bytes.fill(0); last.set(name, { iv, sealed })
      await write(name)
    }),
    drop: name => next(async () => { last.delete(name); await write(name) }),
    /// How many the browser has not taken; and once more, with all that is owed.
    get owed() { return owed.size },
    again: () => next(async () => { if (owed.size) await again() }),
    /// Everything, the key as well.
    async wipe() { await line; last.clear(); owed.clear(); const t = db.transaction(['key', 'disk'], 'readwrite', { durability: 'strict' }); t.objectStore('key').clear(); t.objectStore('disk').clear(); await ended(t); db.close() },
  }
}
