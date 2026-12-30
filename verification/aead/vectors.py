"""Read RustCrypto's six-column Wycheproof fixture. No Vulti code computes the answers."""
import hashlib
import os
from pathlib import Path

def wycheproof():
    cache = Path(os.environ.get("CARGO_HOME", Path.home()/".cargo")) / "registry/src"
    default = next(cache.glob("*/chacha20poly1305-0.10.1/tests/data/wycheproof_xchacha20poly1305.blb"), "")
    src = Path(os.environ.get("XCHACHA_VECTORS", default))
    if not src.is_file():
        raise SystemExit("Set XCHACHA_VECTORS to the pinned RustCrypto .blb fixture")
    data = src.read_bytes()
    if hashlib.sha256(data).hexdigest() != 'b1fcfcb93bc387431b390957214270e53a77746919c9fdfaf62c311d8836c687':
        raise ValueError("Different XChaCha20-Poly1305 corpus")
    offset = 0
    def number():
        nonlocal offset
        x = data[offset]
        offset += 1
        n = x & 127
        while x & 128:
            x = data[offset]
            offset += 1
            n = (n + 1)*128 + (x & 127)
        return n
    def take(size):
        nonlocal offset
        offset += size
        if offset > len(data):
            raise ValueError('Incomplete vector')
        return data[offset-size:offset]
    shared = [take(number()) for _ in range(number())]
    def field():
        tag = number()
        return shared[tag >> 1] if tag & 1 else take(tag >> 1)
    while offset < len(data):
        key, nonce, aad, plain, sealed, status = (field() for _ in range(6))
        if len(key) != 32 or len(nonce) != 24 or status not in (b'\0', b'\1'):
            raise ValueError('Malformed row')
        yield key, nonce, aad, plain, nonce + sealed, bool(status[0])

if __name__ == "__main__":
    import sys
    rows = list(wycheproof())
    good = [r for r in rows if r[-1]]
    if (len(rows),len(good)) != (280,220):
        raise ValueError("Unexpected vector count")
    def call(row):
        *fields, valid = row
        return 'check_row(' + ', '.join(f'"{f.hex()}"' for f in fields) + f', {str(valid).lower()})'
    lines = ['namespace vkaead']
    for offset in range(0,len(rows),16):
        lines.append(f'fn chunk{offset}(i: u64) -> bool {{ match i {{')
        for i,row in enumerate(rows[offset:offset+16],offset):
            lines.append(f'    {i} => {call(row)},')
        lines.append('    _ => false,\n} }')
    lines.append('fn run_case(i: u64) -> bool { match i / 16 {')
    for offset in range(0,len(rows),16):
        lines.append(f'    {offset//16} => chunk{offset}(i),')
    lines.append('    _ => false,\n} }')
    lines.append('test "the verifier catches altered independent answers" {')
    row = next(r for r in good if r[2] and r[3])
    for column in (3,4):
        bad = list(row)
        value = bytearray(row[column])
        value[-1] ^= 1
        bad[column] = value
        lines.append(f'    assert !{call(bad)}')
    for valid in (False,True):
        bad = list(next(r for r in rows if r[-1] == valid))
        bad[-1] = not valid
        lines.append(f'    assert !{call(bad)}')
    lines.append('}')
    Path(sys.argv[1]).write_text('\n'.join(lines)+'\n')
    print('Wycheproof 280 cases (220 valid, 60 invalid), four altered-answer controls')
    print('Short seal and open buffers:', sum(len(r[3])+len(r[4]) for r in good))
    print('Modified opening inputs:', sum(32 + len(r[2]) + 1 + len(r[4]) for r in good))
