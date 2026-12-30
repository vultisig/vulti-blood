globalThis.OffscreenCanvas = class { getContext() { return new Proxy({}, { get: (t, k) => k === 'measureText' ? () => ({ width: 5 }) : t[k] ?? (() => ({})), set: (t, k, v) => (t[k] = v, true) }) } }
globalThis.addEventListener = () => {}
