// The app's page on a host of our own (out.py --host): once it was opened there it opens without a network, and can be installed. This worker holds
// the page's own files, and asks for nothing else. BUILD and FILES are written by out.py; another build is another worker, with a store of its own.
const BUILD = '@@BUILD', FILES = ['@@FILES'], STORE = 'vulti-blood ' + BUILD
// A page's own policy (its meta tag) does not bind its workers, and the relays are called from one. So the page's worker is given it as a header, here:
// without linking it can reach no host but its own, whatever it is told; with it, the four relays besides.
const OFF = '@@OFF', ON = '@@ON'
// All of them or none: a build with half its files is not taken, and the one before stays.
addEventListener('install', e => e.waitUntil((async () => {
  const s = await caches.open(STORE)
  try { await s.addAll(FILES.map(f => new Request(f, { cache: 'reload' }))) } catch (x) { await caches.delete(STORE); throw x }
})()))
// It waits until no page of the build before is open: a vault that is open keeps the files it began with. Then the old ones go.
addEventListener('activate', e => e.waitUntil((async () => {
  for (const k of await caches.keys()) if (k.startsWith('vulti-blood ') && k !== STORE) await caches.delete(k)
  await clients.claim()
})()))
addEventListener('fetch', e => {
  const u = new URL(e.request.url)
  if (e.request.method !== 'GET' || u.origin !== location.origin) return
  e.respondWith((async () => {
    const s = await caches.open(STORE), here = new URL('./', location).pathname
    const page = e.request.mode === 'navigate' && { [here]: 'index.html', [here + 'index.html']: 'index.html', [here + 'link.html']: 'link.html' }[u.pathname]
    if (page) return await s.match(page) || fetch(e.request)
    if (u.pathname !== here + 'worker.js') return await s.match(e.request) || fetch(e.request)
    const on = u.search.endsWith('&link'), got = await s.match('worker.js' + u.search.replace(/&link$/, ''))
    if (!got) return fetch(e.request)
    const h = new Headers(got.headers); h.set('content-security-policy', on ? ON : OFF)
    return new Response(got.body, { status: 200, headers: h })
  })())
})
