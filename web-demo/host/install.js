// On a host of our own: the page's files are held for the next time (sw.js). Where that is refused the app runs all the same, with a network.
const kept = document.getElementById('offline')
if ('serviceWorker' in navigator) navigator.serviceWorker.register('sw.js', { updateViaCache: 'none' }).then(async r => {
  await navigator.serviceWorker.ready
  if (kept) kept.textContent = 'Opens without a network.'
  // Another build is there: it is used once this page is closed. Nobody is interrupted.
  const newer = w => { if (w?.state === 'installed' && navigator.serviceWorker.controller && kept) kept.textContent = 'A newer version is ready: close all its tabs and open it again.' }
  const told = w => w?.addEventListener('statechange', () => newer(w))
  // It may have come before this page was loaded: then nothing changes any more.
  newer(r.waiting); told(r.installing); r.addEventListener('updatefound', () => told(r.installing))
}).catch(e => { console.info('offline:', e.message); if (kept) kept.textContent = 'Needs a network to open.' })
else if (kept) kept.textContent = 'Needs a network to open.'
