// One job of the app on a copy of the module's memory: the key hidden in a picture, most of a minute of it. It gives back the
// picture and lets go of the copy (worker.js).
import { start } from './machine.js?v=15f7e58a'

postMessage({ here: true })
onmessage = async e => {
  const { module, memory, world, dev } = e.data
  try {
    const { exports: x } = await start(module, memory)
    const s = x.blood_alloc(12, 16) >>> 0, n = x.vd_hide(world, dev, s, 3) >>> 0
    if (!n) throw Error('no picture')
    const [id, width, height] = new Uint32Array(x.memory.buffer, s, 3), p = x.blood_alloc(n, 16) >>> 0
    x.vd_made(world, p, n)
    const rgba = x.memory.buffer.slice(p, p + n)
    postMessage({ id, width, height, rgba }, [rgba])
  } catch { postMessage({ id: 0, width: 0, height: 0, rgba: null }) }
}
