"""Which registers a call leaves that depend on the key (EXPERIMENT,
reports/crypto/passkey-scrub.md). The same call with N keys, all else the same;
every register is read at the instruction the export returns to, and those that
are not the same each time are named. No search for known bytes: a mask, a
length or a half of a word shows as well. Values are never printed.

    secrets needles <op> <seed> [id|high|long] NEEDLES GIVEN
    GIVEN=... OP=<op> [N=8] gdb -batch -x regs_vary.py secrets

What is public but made from the key (the public key, the signature) varies
too. k0-k7 and the x87 stack hold ones when the call begins, so that one never
written shows as `untouched`."""
import gdb, hashlib, os, re, struct

run = lambda c: gdb.execute(c, to_string=True)
op = os.environ['OP']
export = {'create': 'vpk_create', 'json': 'vpk_json', 'cose': 'vpk_public', 'register': 'vpk_register', 'assert': 'vpk_assert'}[op]
given = open(os.environ['GIVEN'], 'rb').read()
run('set pagination off'); run('set confirm off'); run('set disable-randomization on')
gdb.execute('break main', to_string=True)
wide = 'avx512f' in open('/proc/cpuinfo').read()
gprs = 'rax rbx rcx rdx rsi rdi rbp r8 r9 r10 r11 r12 r13 r14 r15'.split()

def raw(v): return bytes(v.bytes) if hasattr(v, 'bytes') else None
def word(e): return int(gdb.parse_and_eval(e)) & (1 << 64) - 1
def state():
    s = {r: word('$' + r) for r in gprs}
    for i in range(32 if wide else 16):
        w = [word(f'${"zmm" if wide else "ymm"}{i}.v{8 if wide else 4}_int64[{k}]') for k in range(8 if wide else 4)]
        s[f'xmm{i}'] = tuple(w[:2]); s[f'ymm{i} upper'] = tuple(w[2:4]); s[f'zmm{i} upper'] = tuple(w[4:])
    if wide:
        for i in range(8): s[f'k{i}'] = word(f'$k{i}')
    # st as its 80 bits: mm0-7 lie in them
    for i in range(8): s[f'st{i}'] = re.search(r'raw (0x[0-9a-f]+)', run(f'info registers st{i}')).group(1)
    return s

ONES = (1 << 64) - 1
seen, before = [], None
for n in range(int(os.environ.get('N', 8))):
    key = hashlib.sha256(b'a key of regs_vary.py %d' % n).digest()
    b = bytearray(given)
    if op == 'create':
        b[:32] = b'\x55' + key[1:]
    else:
        at = given.index(b'"private_key":"') + 15
        end = given.index(b'"', at)
        digits = key.hex().encode()[2:]
        # The first digits stay: they say whether it is a key, and refuse it.
        keep = end - at - 48
        b[at + keep:end] = digits[:48]
    path = f"{os.environ['GIVEN']}.{n}"
    open(path, 'wb').write(b)
    run(f'run child blood {op} {len(b)} < {path}')
    where = int(re.search(r'0x[0-9a-f]+', run(f'info address {export}')).group(0), 16)
    gdb.Breakpoint(f'*{where:#x}', internal=True, temporary=True); run('continue')
    assert word('$rip') == where
    if wide:
        for i in range(8): run(f'set var $k{i} = {ONES}')
    back = struct.unpack('<Q', bytes(gdb.selected_inferior().read_memory(word('$rsp'), 8)))[0]
    before = state()
    gdb.Breakpoint(f'*{back:#x}', internal=True, temporary=True); run('continue')
    assert word('$rip') == back
    seen.append(state())
    run('kill')
vary = [r for r in seen[0] if len({s[r] for s in seen}) > 1]
masks = [f'k{i}' for i in range(8)] if wide else []
untouched = [r for r in masks if all(s[r] == ONES for s in seen)]
zero = [r for r in masks if all(s[r] == 0 for s in seen)]
other = [r for r in masks if r not in untouched + zero + vary]
x87 = [f'st{i}' for i in range(8) if any(s[f'st{i}'] != before[f'st{i}'] for s in seen)]
print(f'RESULT {op}, {len(seen)} keys: varies with the key: {", ".join(vary) or "nothing"}; masks untouched: {", ".join(untouched) or "none"}; zero: {", ".join(zero) or "none"}; the same other value: {", ".join(other) or "none"}; x87 changed: {", ".join(x87) or "none"}')
