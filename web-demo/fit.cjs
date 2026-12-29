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
const run = vm.runInNewContext(sizes + '\n' + fit + '\nfit', { all, worker: {}, small, innerHeight: 800, scrollY: 0, devicePixelRatio: 2, $: () => stage })
for (const width of [390, 0, 16, 23, 24, 390, 1440]) {
  stage.clientWidth = width
  small.matches = width <= 820
  calls.length = 0
  run()
  assert.equal(calls.length, width <= 24 ? 0 : Object.keys(all).length)
}
console.log('All screen sizes remain valid through collapse and restore')
