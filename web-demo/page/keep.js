// The app in a page (app.html): what its devices have on their disks, kept in this browser (IndexedDB) and nowhere else. Each is sealed with AES-GCM
// under a key that the browser made and gives to no script. THAT DOES NOT PROTECT IT FROM WHO COPIES THE BROWSER'S PROFILE: Chromium writes such a key
// in the open into the same files (the secure session read it there). Nor from who sits at this browser, nor from another script of this page's
// address. What it does: nothing of a vault lies there as plain text. The vaults' files are sealed by the app besides; the device's keys are not.
const NAME = 'vulti-blood-wasm', enc = new TextEncoder()
const done = r => new Promise((y, n) => { r.onsuccess = () => y(r.result); r.onerror = () => n(r.error); r.onblocked = () => n(Error('blocked')) })
const ended = t => new Promise((y, n) => { t.oncomplete = () => y(); t.onerror = t.onabort = () => n(t.error || Error('not written')) })

/// The store, or a reason why there is none.
export async function store() {
  const r = indexedDB.open(NAME, 1)
  r.onupgradeneeded = () => { r.result.createObjectStore('key'); r.result.createObjectStore('disk') }
  const db = await done(r)
  // Asked for, not promised: without it a browser short of room may clear all of this.
  navigator.storage?.persist?.().catch(() => {})
  let key = await done(db.transaction('key').objectStore('key').get('disk'))
  if (!key) {
    key = await crypto.subtle.generateKey({ name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt'])
    const t = db.transaction('key', 'readwrite', { durability: 'strict' }); t.objectStore('key').put(key, 'disk'); await ended(t)
  }
  const alg = (iv, name) => ({ name: 'AES-GCM', iv, additionalData: enc.encode(name) })
  let line = Promise.resolve()
  return {
    names: () => done(db.transaction('disk').objectStore('disk').getAllKeys()),
    /// The bytes, or null where there are none. What cannot be opened is an error: it is not taken for an empty disk, and written over.
    async get(name) { const x = await done(db.transaction('disk').objectStore('disk').get(name)); return x ? new Uint8Array(await crypto.subtle.decrypt(alg(x.iv, name), key, x.sealed)) : null },
    /// One after another, so that the last one asked for is the one that stays. `bytes` is wiped.
    put(name, bytes) {
      const mine = line.then(async () => {
        const iv = crypto.getRandomValues(new Uint8Array(12)), sealed = await crypto.subtle.encrypt(alg(iv, name), key, bytes)
        bytes.fill(0)
        const t = db.transaction('disk', 'readwrite', { durability: 'strict' }); t.objectStore('disk').put({ iv, sealed }, name); await ended(t)
      })
      line = mine.catch(() => {})
      return mine
    },
    drop(name) { const mine = line.then(async () => { const t = db.transaction('disk', 'readwrite', { durability: 'strict' }); t.objectStore('disk').delete(name); await ended(t) }); line = mine.catch(() => {}); return mine },
    /// Everything, the key as well.
    async wipe() { await line; const t = db.transaction(['key', 'disk'], 'readwrite', { durability: 'strict' }); t.objectStore('key').clear(); t.objectStore('disk').clear(); await ended(t); db.close() },
  }
}
