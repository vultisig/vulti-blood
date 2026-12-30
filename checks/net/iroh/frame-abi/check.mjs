// Run in the build output directory. No network or external dependencies.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';

const max = 1 << 20;
const module = new WebAssembly.Module(readFileSync('frame_probe.wasm'));
assert.deepEqual(WebAssembly.Module.imports(module), []);
const e = new WebAssembly.Instance(module).exports;
e.__wasm_call_ctors?.();
const size = max + 6;
const src = e.blood_alloc(size, 16) >>> 0;
const dst = e.blood_alloc(size, 16) >>> 0;
assert(src && dst);

function wasm(encode, input, capacity) {
    new Uint8Array(e.memory.buffer, src, input.length).set(input);
    new Uint8Array(e.memory.buffer, dst, capacity + 1).fill(0xa5);
    const n = encode === 'error'
        ? e.iroh_error_reason(src, input.length, dst, capacity)
        : e.iroh_frame(+encode, src, input.length, dst, capacity);
    assert(n <= capacity);
    const data = new Uint8Array(e.memory.buffer, dst, capacity + 1);
    const used = Math.max(0, n);
    assert(data.subarray(used).every(byte => byte === 0xa5));
    return [n, Buffer.from(data.subarray(0, used))];
}

function native(encode, input, capacity) {
    const args = [encode === 'error' ? 'error' : encode ? 'encode' : 'decode', String(capacity)];
    const p = spawnSync('./native', args, { input, maxBuffer: 2 * max, timeout: 15000 });
    assert.equal(p.status, 0, String(p.error ?? p.stderr));
    const i = p.stdout.indexOf(10);
    assert(i > 0);
    return [Number(p.stdout.subarray(0, i)), p.stdout.subarray(i + 1)];
}

let calls = 0;
function check(target, encode, data, capacity, expected) {
    const [n, bytes] = target(encode, data, capacity);
    assert.equal(n, typeof expected === 'number' ? expected : expected.length);
    assert(bytes.equals(n < 0 ? Buffer.alloc(0) : expected));
    calls++;
    return bytes;
}

const large = Buffer.alloc(max);
for (let i = 0; i < max; ++i) large[i] = i & 255;
const examples = [
    Buffer.alloc(0), Buffer.from([0, 255, 128, 1]),
    Buffer.from('{"t":"error","reason":"reply sync"}'), large
];
for (const [send, read] of [[native, wasm], [wasm, native]]) {
    for (const data of examples) {
        const wire = Buffer.alloc(data.length + 4);
        wire.writeUInt32BE(data.length);
        data.copy(wire, 4);
        const frame = check(send, true, data, wire.length, wire);
        check(read, false, frame, data.length, data);
    }
    // Reject partial, over-limit, duplicate and trailing frames without output.
    for (const hex of ['', '000000', '0000000201', '00100001', '0000000000000000', '0000000000']) {
        check(read, false, Buffer.from(hex, 'hex'), 16, -1);
    }
    check(send, true, Buffer.alloc(max + 1), 16, -1);
    check(read, false, Buffer.alloc(max + 5), 16, -1);
    check(send, true, Buffer.of(7), 4, -2);
    check(read, false, Buffer.of(0, 0, 0, 1, 7), 0, -2);
    const final = check(send, true, Buffer.of(7), 5, Buffer.of(0, 0, 0, 1, 7));
    check(read, false, final, 1, Buffer.of(7));
}
if (process.argv[2] === '--consumer') {
    assert.equal(typeof e.iroh_error_reason, 'function');
    for (const [send, read] of [[native, wasm], [wasm, native]]) {
        const message = (text) => {
            const data = Buffer.from(text);
            const wire = Buffer.alloc(data.length + 4);
            wire.writeUInt32BE(data.length);
            data.copy(wire, 4);
            return check(send, true, data, wire.length, wire);
        };
        const sync = message('{"t":"error","reason":"reply sync"}');
        check(read, 'error', sync, 10, Buffer.from('reply sync'));
        check(read, 'error', sync, 9, -2);
        check(read, 'error', sync.subarray(0, -1), 10, -1);
        for (const text of ['{', '[]', '{}', '{"t":"error"}', '{"t":"error","reason":123}',
                            '{"t":"other","reason":"x"}']) {
            check(read, 'error', message(text), 16, -4);
        }
        const escaped = message('{"reason":"\\u03bb\\n☂","t":"error"}');
        check(read, 'error', escaped, 6, Buffer.from('λ\n☂'));
    }
}
e.blood_free(dst, size);
e.blood_free(src, size);
console.log(calls, 'frame calls passed, both directions, no WebAssembly imports');
