"""For gdb, on `secrets taint blood <op>` under valgrind (tools/taint.py runs
it): marks as defined again what is public once it is made, where the library
as built makes it, so that what is done with it does not hide the rest:

  mlkem.sample_ntt4    rho, the public seed of the KEM key's matrix
  shares.c384.encode   the ephemeral public key (but not from ecdh384, where
                       it is the shared point)
  signed_message       the transcript's hash, which is signed over
"""
import gdb, os, re, struct, subprocess

run = lambda c: gdb.execute(c, to_string=True)
reg = lambda r: int(gdb.parse_and_eval('$' + r)) & (1 << 64) - 1
def public(a, n): return run(f'monitor make_memory Definedifaddressable {a:#x} {n}')

run('set pagination off'); run('set confirm off')
run('target remote | vgdb --vgdb-prefix=%s' % os.environ['VGDB_PREFIX'])
exe = gdb.current_progspace().filename
entry = int(re.search(r'Entry point address:\s+(0x[0-9a-f]+)', subprocess.check_output(['readelf', '-h', exe], text=True)).group(1), 16)
base = int(re.search(r'AT_ENTRY\D*(0x[0-9a-f]+)', run('info auxv')).group(1), 16) - entry
syms = sorted((base + int(l[0], 16), l[2]) for l in (x.split() for x in subprocess.check_output(['nm', exe], text=True).splitlines()) if len(l) == 3 and l[1] in 'tT')
def at(name):
    a = [x for x, n in syms if f'pairing_pairing.{name}$' in n]
    assert len(a) == 1, (name, a)
    gdb.Breakpoint(f'*{a[0]:#x}', internal=True)
    return a[0]
def inside(pc): return [n for x, n in syms if x <= pc][-1]
matrix, encode, signed = at('mlkem.sample_ntt4'), at('shares.c384.encode'), at('signed_message')
count = {}
while True:
    try: out = run('continue')
    except gdb.error: break
    if not gdb.selected_inferior().pid or 'exited' in out: break
    pc = reg('rip')
    if pc == matrix:
        assert reg('rcx') == 32
        public(reg('rdx'), 32); what = 'rho'
    elif pc == encode:
        back = struct.unpack('<Q', bytes(gdb.selected_inferior().read_memory(reg('rsp'), 8)))[0]
        if 'ecdh384' in inside(back): what = 'shared point: left as it is'
        else: public(reg('rdi'), 104); what = 'ephemeral public key'
    elif pc == signed:
        for r in ('rdx', 'rcx'): public(reg(r), 32)
        what = 'transcript hash'
    else: continue
    count[what] = count.get(what, 0) + 1
print('MARKED', count)
