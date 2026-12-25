"""For gdb, on `secrets mark blood <op>` under valgrind (EXPERIMENT,
reports/crypto/passkey.md). The library as built, key marked as undefined
only once its JSON has been read, so that what the JSON reader does with its
digits does not hide the rest:

    valgrind --vgdb=yes --vgdb-error=0 --log-file=LOG secrets plain blood <op> &
    gdb -batch -x notes/after_parse.py secrets

The key is the 32-byte Vec in what Passkey.from_json gives. What is public
once it is made, the affine public key (p256.encode, or public_point's answer) and the signature
(p256.sig_scalars), is marked as defined again when it gets there."""
import gdb, re, struct, subprocess

def run(c): return gdb.execute(c, to_string=True)
def reg(r): return int(gdb.parse_and_eval('$' + r)) & (1 << 64) - 1
def mem(a, n): return bytes(gdb.selected_inferior().read_memory(a, n))
def mark(how, a, n): run(f'monitor make_memory {how} {a:#x} {n}')

run('set pagination off'); run('set confirm off')
run('target remote | vgdb')
# The symbols from nm: gdb does not take a name with $ in it for an address.
exe = gdb.current_progspace().filename
entry = int(re.search(r'Entry point address:\s+(0x[0-9a-f]+)', subprocess.check_output(['readelf', '-h', exe], text=True)).group(1), 16)
base = int(re.search(r'AT_ENTRY\D*(0x[0-9a-f]+)', run('info auxv')).group(1), 16) - entry
syms = [l.split() for l in subprocess.check_output(['nm', exe], text=True).splitlines()]
def at(what, may_be_inlined=False):
    a = [base + int(l[0], 16) for l in syms if len(l) == 3 and f'passkey_passkey.{what}$' in l[2]
         and not l[2].endswith('.scrub')]  # a @scrub function's wrapper, not its body
    if not a and may_be_inlined: return None
    assert len(a) == 1, (what, a)
    gdb.Breakpoint(f'*{a[0]:#x}', internal=True)
    return a[0]
parse, encode, sig = at('entry.Passkey.from_json'), at('p256.encode', True), at('p256.sig_scalars')
# Where encode is inlined, its caller: the point is public when it returns.
point = None if encode else at('public_point')
def until(a):
    # valgrind also stops for each error it reports (a @scrub wrapper writes to
    # the dead stack below the pointer, which memcheck calls an invalid write)
    gdb.Breakpoint(f'*{a:#x}', internal=True, temporary=True); run('continue')
    n = 0
    while reg('rip') != a:
        n += 1; assert n < 10000; run('continue')
print('breakpoints set')
while True:
    try:
        out = run('continue')
    except gdb.error as e:
        print('ended:', e); break
    if not gdb.selected_inferior().pid or 'exited' in out: break
    pc = reg('rip')
    if pc == parse:
        ways = [reg('rdi'), reg('rsi')]
        back = struct.unpack('<Q', mem(reg('rsp'), 8))[0]
        until(back)
        for into in ways + [reg('rax')]:
            try: words = struct.unpack('<40Q', mem(into, 320))
            except gdb.error: continue
            found = [i for i in range(39) if words[i] > 1 << 20 and words[i + 1] == 32]
            if found: break
        print('places of a 32-byte Vec in the passkey:', found)
        assert found
        for a in {words[i] for i in found}: mark('undefined', a, 32)
    elif pc == encode:
        print('p256.encode: the affine point is public')
        mark('defined', reg('rdi'), 104)
    elif pc == point:
        out_at = reg('rsi')
        back = struct.unpack('<Q', mem(reg('rsp'), 8))[0]
        until(back)
        print('public_point: the encoded point is public')
        mark('defined', out_at, 65)
    elif pc == sig:
        print('p256.sig_scalars: the signature is public')
        mark('defined', reg('rsi'), 64)
