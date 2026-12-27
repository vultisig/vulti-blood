// The page: three frames, the visitor's fingers and keys, and a path of a few steps that nobody has to take.
import { EV, start } from './machine.js'

const $ = id => document.getElementById(id)
const sleep = ms => new Promise(r => setTimeout(r, ms))
const small = matchMedia('(max-width: 820px)'), still = matchMedia('(prefers-reduced-motion: reduce)')
const PRESS = new Set([7, 9, 12, 64, 65, 66, 69, 73]), FIELD = new Set([8, 72])
// The size of each screen in the app's points: as a window of the app, a phone and a watch have them.
const SIZE = { laptop: small => small ? [460, 660] : [820, 620], phone: () => [390, 760], watch: () => [198, 242] }

let machine = null, all = {}, run = 0, wasm = null, guiding = true, seen = {}, busy = false
const marks = window.demoMarks = { begun: performance.now() }

async function open() {
  const mine = ++run
  try {
    wasm ||= await fetch('demo.wasm').then(async r => { if (!r.ok) throw Error('demo.wasm: ' + r.status); return r.arrayBuffer() })
    marks.loaded ||= performance.now()
    const dark = matchMedia('(prefers-color-scheme: dark)').matches
    const m = await start(wasm)
    if (mine !== run) return m.close()
    machine = m
    marks.compiled ||= performance.now()
    for (const [id, name] of [['laptop', 'Laptop'], ['phone', 'Phone'], ['watch', '']]) {
      const box = $(id), canvas = box.querySelector('canvas'), [w, h] = SIZE[id](small.matches)
      const d = name ? machine.device(name, canvas, w, h, dark, still.matches) : machine.watch(canvas)
      all[id] = Object.assign(d, { key: id, box, canvas, screen: box.querySelector('.screen') })
      box.hidden = false
      hands(d)
    }
    $('loading').hidden = true
    $('guide').hidden = !guiding
    seen = {}
    fit()
    marks.first ||= performance.now()
    look()
  } catch (e) {
    console.error(e)
    $('loading').hidden = false
    $('loading').textContent = 'This browser could not start the demo. It needs WebAssembly with SIMD.'
  }
}

function fit() {
  if (!machine) return
  const wide = $('stage').clientWidth, high = Math.max(420, innerHeight - $('stage').getBoundingClientRect().top - scrollY - 70)
  const k = Math.min(1.1, (wide - 34 * 2 - 100) / (820 + 390 + 198), high / 800)
  for (const id in all) {
    const d = all[id], [w, h] = SIZE[id](small.matches)
    const z = small.matches ? Math.min(id === 'watch' ? 1.3 : 1.1, (wide - 24) / w) : Math.max(.5, k)
    d.screen.style.width = w * z + 'px'
    d.screen.style.height = h * z + 'px'
    if (id === 'laptop') d.box.querySelector('.lights').style.transform = `scale(${z})`
    d.resize(z * Math.min(3, devicePixelRatio || 1), w, h)
  }
}
let fitting = 0
addEventListener('resize', () => { cancelAnimationFrame(fitting); fitting = requestAnimationFrame(fit) })
small.addEventListener('change', fit)

// ---- fingers and keys

const KEYS = { Tab: 9, Enter: 13, Escape: 27, Backspace: 127, ArrowUp: 63232, ArrowDown: 63233, ArrowLeft: 63234, ArrowRight: 63235, Delete: 63272, Home: 63273, End: 63275, PageUp: 63276, PageDown: 63277 }
const NAMED = { undo: 'z', cut: 'x', copy: 'c', selectAll: 'a' }

function hands(d) {
  const { screen } = d
  // What a visitor types goes into a field nobody sees: so a phone shows its keyboard, and an input method works.
  const pen = screen.querySelector('textarea') || screen.appendChild(document.createElement('textarea'))
  pen.setAttribute('aria-label', d.key + ' keyboard'); pen.autocapitalize = 'off'; pen.autocomplete = 'off'; pen.spellcheck = false; pen.setAttribute('autocorrect', 'off')
  pen.tabIndex = d.key === 'watch' ? -1 : 0
  const at = e => { const r = screen.getBoundingClientRect(); return [(e.clientX - r.left) * d.width / r.width, (e.clientY - r.top) * d.height / r.height] }
  let down = null, scrolling = false, composing = false
  const place = () => {
    if (d.focus) { const z = screen.clientWidth / d.width; pen.style.left = Math.max(0, d.focus.x * z) + 'px'; pen.style.top = Math.max(0, d.focus.y * z) + 'px' }
  }
  screen.onpointerdown = e => {
    if (e.button || !e.isPrimary) return
    e.preventDefault()
    screen.setPointerCapture(e.pointerId)
    down = { at: at(e), y: e.clientY, touch: e.pointerType !== 'mouse' }
    scrolling = false
    d.point(EV.move, ...down.at)
    d.point(EV.down, ...down.at)
  }
  screen.onpointermove = e => {
    const p = at(e)
    // A finger that moves scrolls; a mouse that moves drags.
    if (down?.touch) {
      const dy = e.clientY - down.y
      if (!scrolling && Math.abs(dy) < 8) return
      if (!scrolling) { scrolling = true; d.step(EV.blur) }
      down.y = e.clientY
      d.step(EV.scroll, 0, 0, Math.round(dy * 16 * d.width / screen.clientWidth))
    } else if (e.isPrimary) d.point(EV.move, ...p)
  }
  screen.onpointerup = e => {
    if (!down) return
    const p = at(e)
    down = null
    if (scrolling) return
    d.point(EV.up, ...p)
    if (e.pointerType !== 'mouse') d.step(EV.move, 0, -160, -160)
    place()
    // On a touch screen the keyboard comes only for a field.
    if (e.pointerType === 'mouse' || d.focus?.field) pen.focus({ preventScroll: true }); else pen.blur()
    look()
  }
  screen.onpointercancel = () => { down = null; d.step(EV.blur) }
  screen.onpointerleave = () => { if (!down) d.step(EV.move, 0, -160, -160) }
  screen.onwheel = e => {
    if (e.ctrlKey) return
    e.preventDefault()
    d.point(EV.move, ...at(e))
    const n = e.deltaMode === 1 ? 24 : e.deltaMode === 2 ? d.height : 1
    d.step(EV.scroll, 0, Math.round(-e.deltaX * n * 16), Math.round(-e.deltaY * n * 16))
  }
  const send = (key, mods) => { d.step(EV.key, mods, key); place(); look() }
  pen.onfocus = () => screen.classList.toggle('focus', pen.matches(':focus-visible') && !down)
  pen.onblur = () => { screen.classList.remove('focus'); composing = false }
  pen.onkeydown = e => {
    if (e.isComposing || composing) return
    const cmd = e.metaKey || e.ctrlKey, mods = (cmd ? 1 : 0) | (e.shiftKey ? 2 : 0) | (e.altKey ? 4 : 0)
    // The way out for who has no mouse: Escape twice leaves the device to the page.
    if (e.key === 'Tab' && pen.dataset.out) { delete pen.dataset.out; return }
    if (e.key === 'Escape') pen.dataset.out = '1'; else if (e.key !== 'Shift') delete pen.dataset.out
    if (KEYS[e.key]) { e.preventDefault(); send(KEYS[e.key], mods); return }
    if (cmd && !e.altKey && ['a', 'c', 'x', 'z', 'f', 'n', 'l'].includes(e.key.toLowerCase())) { e.preventDefault(); send(e.key.toLowerCase().charCodeAt(0), mods) }
  }
  pen.oncompositionstart = () => { composing = true }
  pen.oncompositionend = e => { composing = false; if (e.data) d.type(e.data); pen.value = ''; look() }
  pen.oninput = e => {
    if (composing) return
    // A phone's keyboard says "delete" without a key.
    if (e.inputType === 'deleteContentBackward') send(127, 0)
    else if (e.inputType === 'insertLineBreak') send(13, 0)
    else for (const c of pen.value) c === ' ' ? d.step(EV.key, 0, 32) : d.type(c)
    pen.value = ' '; pen.setSelectionRange(1, 1)
    if (e.inputType !== 'deleteContentBackward') pen.value = ''
    look()
  }
  pen.onpaste = e => { e.preventDefault(); const t = e.clipboardData.getData('text/plain'); if (t) d.type(t); look() }
  d.onclip = t => { navigator.clipboard?.writeText(t).catch(() => {}); note(d, 'Copied', 1400) }
  d.ontouch = () => note(d, 'Fingerprint: yes', 1500, '<path d="M6 11a6 6 0 0 1 12 0v2M9 20c1-2.500 1-5 1-8a2 2 0 0 1 4 0c0 3.500 0 6-1.500 9M6 17c.6-1.700.700-3.500.700-5M17.300 17c-.200 1-.500 2-.9 3"/>')
  // One thread: while the key is hidden in a picture nothing here can move. Said before it begins.
  d.onhide = on => { d.box.querySelector('.slow')?.remove(); if (on) { const n = note(d, 'This takes a browser up to a minute, and the page stands still', 0); n.classList.add('slow') } }
  d.onframe = () => soon()
}

function note(d, text, ms, picture) {
  d.box.querySelector('span.note')?.remove()
  const n = document.createElement('span')
  n.className = 'note'; n.setAttribute('role', 'status')
  if (picture) n.innerHTML = `<svg viewBox="0 0 24 24" aria-hidden="true">${picture}</svg>`
  n.append(text)
  d.screen.append(n)
  if (ms) setTimeout(() => n.remove(), ms)
  return n
}

// ---- the camera: a code on one screen, and another device held up to it

const pairOf = () => { for (const [a, b] of [['laptop', 'phone'], ['phone', 'laptop']]) if (all[a]?.code && all[b] && !all[b].code && !all[b].open) return [all[a], all[b]]; return null }
function hold([shows, reads]) { const ok = reads.scan(shows.id); note(reads, ok ? 'Code seen' : 'No code there', 1200); front(reads.key); look(); return ok }

$('phone').onpointerdown = e => {
  const box = $('phone'), pair = pairOf()
  if (!pair || pair[1].key !== 'phone' || e.target.closest('.screen')) return
  e.preventDefault()
  const from = [e.clientX, e.clientY]
  box.setPointerCapture(e.pointerId); box.classList.add('held')
  box.onpointermove = m => { box.style.transform = `translate(${m.clientX - from[0]}px,${m.clientY - from[1]}px) rotate(-2deg)` }
  box.onpointerup = box.onpointercancel = () => {
    const a = $('laptop').getBoundingClientRect(), b = box.getBoundingClientRect()
    box.onpointermove = box.onpointerup = box.onpointercancel = null
    box.classList.remove('held'); box.style.transform = ''
    if (b.left < a.right - 60 && b.right > a.left && pairOf()) hold(pairOf())
  }
}

function camera() {
  const pair = pairOf()
  for (const id of ['laptop', 'phone']) {
    const want = pair && pair[1].key === id && !busy, had = $(id).querySelector('button.note')
    if (want && !had) {
      const b = document.createElement('button')
      b.type = 'button'; b.className = 'note'; b.textContent = `Hold up to the ${pair[0].key}'s code`
      b.onpointerdown = e => e.stopPropagation()
      b.onclick = () => { const p = pairOf(); if (p) hold(p) }
      $(id).append(b)
    } else if (!want) had?.remove()
  }
  $('phone').classList.toggle('lift', !!pair && pair[1].key === 'phone')
}

// ---- the path

const named = (d, text, set) => {
  const ns = d.tree().nodes.filter(n => set.has(n.role) || (set === FIELD && n.role === 0 && n.text)).filter(n => !(n.flags & 8))
  return ns.find(n => n.text === text) || ns.find(n => n.text.startsWith(text)) || ns.find(n => n.text.includes(text))
}
const has = (d, text) => d.tree().nodes.some(n => n.text.includes(text))
/// Presses what a visitor would press, by its name, and waits until it is there.
async function press(d, text, most = 12000) {
  const mine = run, until = performance.now() + most
  front(d.key)
  for (;;) {
    if (mine !== run) throw Error('restarted')
    const n = named(d, text, PRESS)
    if (n) { await sleep(still.matches ? 40 : 380); d.act(named(d, text, PRESS)?.id ?? n.id, false); return sleep(60) }
    if (performance.now() > until) throw Error(`no "${text}" on the ${d.key}`)
    await sleep(60)
  }
}
async function write(d, field, text) {
  const n = named(d, field, FIELD)
  if (!n) throw Error(`no field "${field}" on the ${d.key}`)
  d.act(n.id, true)
  for (const c of text) { d.type(c); if (!still.matches) await sleep(24) }
}
async function until(what, most = 20000) { const mine = run, end = performance.now() + most; while (!what()) { if (mine !== run) throw Error('restarted'); if (performance.now() > end) throw Error('it took too long'); await sleep(80) } }

const LOGINS = [['bridge.example', 'ada', ''], ['amber.example', 'ada@mail.example', 'JBSWY3DPEHPK3PXP']]
async function login(d, [site, user, code]) {
  await press(d, 'Add'); await press(d, 'Login')
  await write(d, 'Site', site); await write(d, 'Username', user)
  await press(d, 'Generate password')
  if (code) { await press(d, 'Enter setup key'); await write(d, 'Setup key', code); await press(d, 'Add') }
  await press(d, 'Save')
  await until(() => d.entries > 0 && !named(d, 'Save', PRESS))
}

const STEPS = [
  { title: 'Make a vault', at: 'laptop', say: 'On the laptop press <b>Add vault</b>, then <b>This computer, a phone and an emergency key</b>, and give it a name.',
    done: s => s.vault || all.laptop.code,
    async show(l) { await press(l, 'Add vault'); await press(l, 'This computer, a phone'); await write(l, 'Vault name', 'Demo'); await write(l, 'Vault name again', 'Demo'); await press(l, 'Create vault'); await until(() => l.code) } },
  { title: 'Add the phone', at: 'phone', say: 'The laptop shows a code. Hold the phone up to it: drag the phone by its edge onto the laptop, or press the button on it.',
    done: s => s.both,
    async show(l, p) { await until(() => l.code); hold([l, p]); await until(() => seen.both) } },
  { title: 'Keep an emergency key', at: 'laptop', say: 'It opens the vault with one device, if the other is lost. Make one here as a <b>QR code</b> (save it, and <b>Choose image</b> gives it back for the check), or press <b>Saved on my other device</b> on both to skip it.',
    done: s => s.opened,
    async show(l, p) { for (const d of [p, l]) if (d.at !== 'unlocked') await press(d, 'Saved on my other device'); await until(() => seen.opened) } },
  { title: 'Let a watch help', at: 'watch', say: 'A watch can help the phone unlock. It never gets the vault. This one is only a sketch: press the tick.',
    done: s => s.watch,
    async show(l, p, w) { w.told(1); front('watch'); await sleep(700); await press(w, 'Be a co-signer'); await until(() => w.open) } },
  { title: 'Add logins', at: 'laptop', say: 'Press <b>+</b>, <b>Login</b>, fill it in and save. Give one a 2FA code with <b>Enter setup key</b>: JBSWY3DPEHPK3PXP is a made-up one. Watch it arrive on the phone.',
    done: s => s.logins >= 2,
    async show(l) { for (const x of LOGINS.slice(Math.min(1, l.entries))) await login(l, x); await until(() => all.phone.entries >= 2) } },
  { title: 'Search', at: 'phone', say: 'On the phone type a few letters into <b>Search</b>.',
    done: s => s.searched,
    async show(l, p) { front('phone'); await write(p, 'Search', 'amb'); await sleep(900) } },
  { title: 'Lock, then Get', at: 'laptop', say: 'Press <b>Lock</b> on the laptop. While locked it still finds one login at a time: type <b>amber</b> and press <b>Get</b>.',
    done: s => s.got,
    async show(l) { if (l.open) { while (named(l, 'Back', PRESS)) await press(l, 'Back'); await press(l, 'Lock') } await until(() => !l.open); await sleep(1200); await write(l, 'Site, App or File', 'amber'); await press(l, 'Get'); await until(() => seen.got) } },
  { title: 'Ask the phone for the 2FA code', at: 'phone', say: 'The locked laptop has only half of that code. The phone has the other half: press <b>Show code</b> on it.',
    done: s => s.code,
    async show(l, p) { await press(p, 'Show code'); await until(() => seen.code) } },
  { title: 'Unlock with the other device', at: 'laptop', say: 'Lock the phone too. On the laptop empty the field, press <b>Unlock</b>, type the vault\'s name, and hold the phone up to the code: both open.',
    done: s => s.again,
    async show(l, p) {
      if (named(p, 'Done', PRESS)) await press(p, 'Done')
      if (p.open) p.lock()
      // What Get found steps aside when its field is empty.
      const f = named(l, 'Site, App or File', FIELD)
      if (f && !named(l, 'Unlock', PRESS)) { l.act(f.id, true); l.step(EV.key, 1, 97); l.step(EV.key, 0, 127) }
      await press(l, 'Unlock'); await write(l, 'Vault name', 'Demo'); await press(l, 'Unlock'); await until(() => l.code); await sleep(600); hold([l, p]); await until(() => l.open)
    } },
]
const DONE = { title: 'That is the path', say: 'Go on as you like: notes, cards, files, <b>Password health</b>, <b>Settings</b>. Restart demo begins anew with nothing kept.' }

/// What has happened so far, read off the screens.
function learn() {
  const { laptop: l, phone: p, watch: w } = all
  const was = { ...seen }
  if (l.vault || p.vault || l.code) seen.vault ||= l.vault || p.vault
  const lt = l.tree(), pt = p.tree(), text = t => t.nodes.map(n => n.text).join('\n'), ls = text(lt), ps = text(pt)
  if (/^emergency|^unlocked|^keepbackup/.test(pt.screen)) seen.both = true
  l.at = lt.screen; p.at = pt.screen
  // The vault is open on both, and its list is what they show.
  if (l.at === 'unlocked' && p.at === 'unlocked') seen.opened = true
  if (w.open) seen.watch = true
  seen.logins = Math.max(seen.logins || 0, l.entries, p.entries)
  if (/Search \/ ./.test(ls + '\n' + ps)) seen.searched = true
  if (seen.logins && !l.open && /Copy password/.test(ls) && lt.screen === 'locked') seen.got = true
  if (seen.got && /seconds left|Copy code/.test(ps) && /2FA|One-time code/.test(ps)) seen.code = true
  if (was.shut && l.open) seen.again = true
  if (seen.logins && !l.open && l.vault) seen.shut = true
  // The sketch of a watch hears what the phone did.
  if (seen.opened && !was.opened) w.told(1)
  if (was.pshut && p.open) w.told(2)
  seen.pshut = p.vault && !p.open
  if (seen.code && !was.code) w.told(3)
}
const at = () => { const i = STEPS.findIndex(s => !s.done(seen)); return i < 0 ? STEPS.length : i }
let drawn = ''
function look() {
  if (!machine) return
  learn(); camera()
  const i = at(), s = STEPS[i] || DONE
  const key = i + ' ' + busy
  if (key !== drawn) {
    if (drawn.split(' ')[0] !== String(i) && s.at && small.matches && !busy) front(s.at)
    drawn = key
    $('count').textContent = i < STEPS.length ? `Step ${i + 1} of ${STEPS.length}` : 'Done'
    $('dots').replaceChildren(...STEPS.map((x, n) => { const l = document.createElement('li'); l.className = n < i ? 'done' : n === i ? 'now' : ''; l.title = x.title; return l }))
    $('title').textContent = s.title
    $('say').innerHTML = s.say
    $('show').hidden = !s.show
    $('show').disabled = busy
    $('show').textContent = busy ? 'Showing…' : 'Show me'
    for (const b of $('tabs').children) b.classList.toggle('calls', b.dataset.to === s.at && !b.classList.contains('on'))
  }
  read()
}
let waits = 0
const soon = () => { waits ||= setTimeout(() => { waits = 0; look() }, 250) }

function front(id) {
  for (const b of $('tabs').children) { b.classList.toggle('on', b.dataset.to === id); b.setAttribute('aria-pressed', b.dataset.to === id) }
  for (const x of ['laptop', 'phone', 'watch']) $(x).classList.toggle('front', x === id)
}
/// What the screens say, for who cannot see them: each device's controls as real buttons, beside its picture.
function read() {
  for (const id in all) {
    const d = all[id], box = d.box.querySelector('.reader') || d.box.appendChild(Object.assign(document.createElement('div'), { className: 'reader' }))
    const { nodes } = d.tree(), key = nodes.map(n => n.id + n.text).join()
    if (box.dataset.key === key) continue
    box.dataset.key = key
    const held = document.activeElement?.dataset?.node
    box.setAttribute('role', 'group'); box.setAttribute('aria-label', id + ' screen')
    box.replaceChildren(...nodes.filter(n => n.text).map(n => {
      const e = document.createElement(PRESS.has(n.role) || FIELD.has(n.role) ? 'button' : n.role === 5 ? 'h3' : 'p')
      e.textContent = n.text
      if (e.tagName === 'BUTTON') {
        e.type = 'button'; e.tabIndex = -1; e.disabled = !!(n.flags & 8); e.dataset.node = id + n.id
        e.onclick = () => { d.act(n.id, FIELD.has(n.role)); if (FIELD.has(n.role)) d.screen.querySelector('textarea').focus({ preventScroll: true }); look() }
      }
      return e
    }))
    if (held) box.querySelector(`[data-node="${held}"]`)?.focus({ preventScroll: true })
  }
}

$('show').onclick = async () => {
  const i = at(), mine = run
  if (busy || !STEPS[i]) return
  let failed = false
  busy = true; look()
  try { await STEPS[i].show(all.laptop, all.phone, all.watch) } catch (e) { if (mine === run) { console.warn('guide:', e.message); failed = true } }
  if (mine === run) { busy = false; look(); if (failed) $('say').textContent = 'That did not go through from here. Do the step by hand, or restart the demo.' }
}
$('skip').onclick = () => { guiding = false; $('guide').hidden = true; fit() }
$('tabs').onclick = e => { if (e.target.dataset.to) { front(e.target.dataset.to); drawn = drawn && drawn + '.'; look() } }
$('restart').onclick = () => {
  for (const id in all) { all[id].stop(); all[id].box.hidden = true; all[id].box.querySelectorAll('.note').forEach(n => n.remove()); all[id].box.querySelector('.reader')?.replaceChildren() }
  machine?.close(); machine = null; all = {}; busy = false; drawn = ''; guiding = true
  $('loading').hidden = false; $('loading').textContent = 'Starting anew…'
  front('laptop'); open()
}
window.demo = { get all() { return all }, get machine() { return machine }, get seen() { return seen } }
front('laptop')
open()
