// Test the live page's resize arithmetic without a browser or network.
const { strict: assert } = require('node:assert')
const fs = require('node:fs'), path = require('node:path'), vm = require('node:vm')
const source = fs.readFileSync(path.join(__dirname, 'page/demo.js'), 'utf8')
const sizes = source.match(/^const SIZE = .*$/m)[0]
const fit = source.slice(source.indexOf('function fit() {'), source.indexOf('let fitting ='))
const stage = { clientWidth: 0, getBoundingClientRect: () => ({ top: 520 }) }
const all = {}, calls = []
for (const id of ['laptop', 'phone', 'phone2', 'watch', 'help', 'fill']) {
  all[id] = { screen: { style: {} }, box: { querySelector: () => ({ style: {} }) },
    resize(scale, w, h) {
      for (const span of [scale * w, scale * h]) assert.ok(Number.isFinite(span) && Math.round(span) > 0, id + ' invalid canvas edge ' + span)
      calls.push(id)
    } }
}
const small = { matches: true }
const run = vm.runInNewContext(sizes + '\n' + fit + '\nfit', { all, worker: {}, opened: true, APP: false, small, innerHeight: 800, scrollY: 0, devicePixelRatio: 2, $: () => stage })
for (const width of [390, 0, 16, 23, 24, 390, 1440]) {
  stage.clientWidth = width
  small.matches = width <= 820
  calls.length = 0
  run()
  assert.equal(calls.length, width <= 24 ? 0 : Object.keys(all).length)
}
// The app's own page: the laptop's app has all the room, and a frame that is folded away asks for nothing.
const room = source.slice(source.indexOf('function room() {'), source.indexOf('const SIZE = '))
for (const two of [false, true]) {
  const own = vm.runInNewContext(room + sizes + '\n' + fit + '\nfit', { all, worker: {}, opened: true, APP: true, two, small, innerHeight: 800, innerWidth: 1440, scrollY: 0, devicePixelRatio: 2, $: () => stage })
  for (const width of [390, 0, 16, 24, 390, 1440]) { stage.clientWidth = width; small.matches = width <= 820; calls.length = 0; own(); assert.equal(calls.length, width <= 24 ? 0 : Object.keys(all).length, 'the app\'s page at ' + width) }
}
console.log('All screen sizes remain valid through collapse and restore')

// The worker paints once at scale 1 before a resize can arrive. Match the
// backing store to the logical device at transfer, including on reopen.
const fresh = source.slice(source.indexOf('function fresh(id) {'), source.indexOf('async function open()'))
const create = vm.runInNewContext(sizes + '\n' + fresh + '\nfresh', {
  all: {}, APP: false, small, remote: () => ({}), $: () => ({ querySelector: () => ({ replaceWith() {} }) }),
  document: { createElement: () => ({
    width: 300, height: 150,
    transferControlToOffscreen() { return [this.width, this.height] }
  }) }
})
for (const mobile of [false, true]) {
  small.matches = mobile
  for (const [id, width, height] of [
    ['fill', 380, 320], ['help', mobile ? 380 : 640, mobile ? 520 : 560],
    ['laptop', mobile ? 460 : 820, mobile ? 660 : 620],
    ['phone', 390, 760], ['phone2', 390, 760], ['watch', 198, 242]
  ]) {
    assert.deepEqual(create(id), [width, height], id + ' first paint')
  }
}
console.log('All six canvases start at their logical sizes at both breakpoints')
