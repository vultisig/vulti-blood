"""What a call leaves at the very instruction it returns to: registers, the
dead stack, the heap (EXPERIMENT, reports/crypto/passkey-scrub.md). `secrets
residue` looks a little later, after some of the harness's own code.

    secrets needles <op> <seed> NEEDLES GIVEN
    NEEDLES=... GIVEN=... OP=<op> gdb -batch -x at_return.py secrets

At the export's first instruction 768 KiB of stack below it are filled with a
pattern, and every place that already holds a secret (the caller's own
buffers) is noted; what is there when the call returns and was not is its
doing. The answer's buffer is left out. Counts: places, the longest run, and
how many different bytes of the form in all."""
import gdb, os, re, struct

run = lambda c: gdb.execute(c, to_string=True)
reg = lambda r: int(gdb.parse_and_eval('$' + r)) & (1 << 64) - 1
op = os.environ['OP']
export = {'create': 'vpk_create', 'json': 'vpk_json', 'cose': 'vpk_public', 'register': 'vpk_register', 'assert': 'vpk_assert'}[op]
blob, forms, at = open(os.environ['NEEDLES'], 'rb').read(), [], 0
def part():
    global at
    n = struct.unpack_from('<I', blob, at)[0]
    at += 4 + n
    return blob[at - n:at]
while at < len(blob): forms.append((part().decode(), part()))
size = os.path.getsize(os.environ['GIVEN'])

run('set pagination off'); run('set confirm off'); run('handle SIGSEGV SIGILL SIGBUS SIGFPE SIGABRT nostop noprint pass')
run('break main'); run(f"run child blood {op} {size} < {os.environ['GIVEN']}")
me = gdb.selected_inferior()
gdb.Breakpoint('*' + hex(int(re.search(r'0x[0-9a-f]+', run(f"info address {export}")).group(0), 16)), internal=True)
run('continue')

def maps():
    for l in open(f'/proc/{me.pid}/maps'):
        f = l.split()
        if f[1].startswith('rw') and not (len(f) > 5 and f[5].startswith('[v')):
            a, z = (int(x, 16) for x in f[0].split('-'))
            yield a, z, 'stack' if len(f) > 5 and f[5] == '[stack]' else 'heap'

windows = {}
for i, (_, form) in enumerate(forms):
    for o in range(len(form) - 7): windows.setdefault(form[o:o + 8], (i, o))
any_window = re.compile(b'|'.join(re.escape(w) for w in windows), re.S)

def hits(data, base):
    """(address, form, offset in it, length), one for each place."""
    pos = 0
    while m := any_window.search(data, pos):
        i, o = windows[m.group(0)]
        form, n = forms[i][1], 8
        while o + n < len(form) and m.start() + n < len(data) and data[m.start() + n] == form[o + n]: n += 1
        yield base + m.start(), i, o, n
        pos = m.start() + n

def look():
    out = []
    with open(f'/proc/{me.pid}/mem', 'rb', 0) as mem:
        for a, z, kind in maps():
            mem.seek(a)
            out += [(kind, *h) for h in hits(mem.read(z - a), a)]
    return out

if os.environ.get('UNRESOLVED'):
    # As if no function of libc had been called yet, in a program linked with
    # -z lazy: each slot of the table gets back what the file has there.
    import subprocess
    exe = gdb.current_progspace().filename
    tool = lambda *a: subprocess.check_output(['readelf', '-W', *a, exe], text=True)
    entry = int(re.search(r'Entry point address:\s+(0x[0-9a-f]+)', tool('-h')).group(1), 16)
    base = int(re.search(r'AT_ENTRY\D*(0x[0-9a-f]+)', run('info auxv')).group(1), 16) - entry
    loads = [[int(x, 16) for x in l.split()[1:6]] for l in tool('-l').splitlines() if l.split()[:1] == ['LOAD']]
    slots = re.findall(r'^([0-9a-f]+)\s+\S+\s+R_X86_64_JUMP_SLO\w*\s+\S+\s+(\S+)', tool('-r'), re.M)
    assert slots, 'not linked with -z lazy'
    data = open(exe, 'rb').read()
    for at_, name in slots:
        v = int(at_, 16)
        off = next(v - l[1] + l[0] for l in loads if l[1] <= v < l[1] + l[3])
        me.write_memory(base + v, struct.pack('<Q', base + struct.unpack_from('<Q', data, off)[0]))
rsp = reg('rsp')
word = lambda k: struct.unpack('<Q', bytes(me.read_memory(rsp + 8 * k, 8)))[0]
answer, room = {'create': lambda: (word(6), word(7)), 'json': lambda: (reg('rdx'), reg('rcx')), 'cose': lambda: (reg('rcx'), reg('r8')),
                'register': lambda: (reg('r8'), reg('r9')), 'assert': lambda: (reg('r8'), reg('r9'))}[op]()
run('set var *(char*)($rsp-800000) = 0')  # makes the stack grow
me.write_memory(rsp - 786432, b'\xa5' * 786432)
before = {h[1] for h in look()}
back = word(0)
gdb.Breakpoint('*' + hex(back), internal=True, temporary=True)
run('continue')
assert reg('rip') == back
used = bytes(me.read_memory(rsp - 786432, 786432))
depth = 786432 - next((i for i, b in enumerate(used) if b != 0xa5), 786432)
found = [h for h in look() if h[1] not in before and not answer <= h[1] < answer + room]
regs = []
for r in 'rax rbx rcx rdx rsi rdi rbp r8 r9 r10 r11 r12 r13 r14 r15'.split(): regs.append(struct.pack('<Q', reg(r)))
low = regs  # what the baseline build can use; the rest only through libc's own choice
high = []   # zmm0-15 above bit 255 and zmm16-31: libc's memcpy uses those from 16 up where there is AVX-512
wide = 'zmm' if 'avx512f' in open('/proc/cpuinfo').read() else 'ymm'
for i in range(32 if wide == 'zmm' else 16):
    for k in range(8 if wide == 'zmm' else 4):
        w = struct.pack('<Q', int(gdb.parse_and_eval(f'${wide}{i}.v{8 if wide == "zmm" else 4}_int64[{k}]')) & (1 << 64) - 1)
        (low if i < 16 and k < 4 else high).append(w)
if wide == 'zmm':  # the mask registers
    for i in range(8): high.append(struct.pack('<Q', int(gdb.parse_and_eval(f'$k{i}')) & (1 << 64) - 1))
found += [('registers', 0, *h[1:]) for h in hits(b''.join(low), 0)] + [('registers zmm16-31, k', 0, *h[1:]) for h in hits(b''.join(high), 0)]
sums = {}
for kind, a, i, o, n in found:
    s = sums.setdefault((forms[i][0], kind), [0, 0, set()])
    s[0] += 1; s[1] = max(s[1], n); s[2] |= set(range(o, o + n))
ok = reg('rax')
print(f'RESULT {op}: {"answered" if 0 < ok < 1 << 63 else "trapped" if ok == 0 else "refused"}, {depth} bytes of stack used; ' + ('; '.join(f'{f}, {k}: {c} places, longest {m}, {len(s)} of {len(forms[[x[0] for x in forms].index(f)][1])} bytes' for (f, k), (c, m, s) in sorted(sums.items())) or 'nothing found'))
run('kill')
