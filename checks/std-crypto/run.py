#!/usr/bin/env python3
"""std.crypto of the compiler in use against Wycheproof's vectors and Python's hashlib (OpenSSL).

    python3 checks/std-crypto/run.py [folder of the vectors, target/wycheproof-std]

The ports are compared with the Rust one by one, and std.crypto only through them. Here it stands alone:
every function of it that takes or makes key material and that the ports or the network call. The vectors
are C2SP/wycheproof's at one pinned commit, fetched when they are not there and checked by SHA256SUMS.
Prints the compiler and the counts; fails for any difference. ONE=x changes an expected byte of every
xth case, to show that it can fail."""
import ctypes, hashlib, hmac, json, os, random, subprocess, sys
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
COMMIT = 'cb2308fa39a7451e03405ef4796d62dc9924d82d'
VECTORS = Path(sys.argv[1] if len(sys.argv) > 1 else ROOT/'target/wycheproof-std')
WORK = ROOT/'target/std-crypto'
ONE = int(os.environ.get('ONE', '0'))


def fetch():
    VECTORS.mkdir(parents=True, exist_ok=True)
    for line in (HERE/'SHA256SUMS').read_text().splitlines():
        want, name = line.split()
        f = VECTORS/name
        if not f.exists():
            subprocess.run(['curl', '-fsS', '--retry', '3', '-o', f,
                            f'https://raw.githubusercontent.com/C2SP/wycheproof/{COMMIT}/testvectors_v1/{name}'], check=True)
        if hashlib.sha256(f.read_bytes()).hexdigest() != want:
            sys.exit(f'{name} is not the pinned file')


def build():
    WORK.mkdir(parents=True, exist_ok=True)
    out = WORK/('libvstd.dylib' if sys.platform == 'darwin' else 'libvstd.so')
    env = dict(os.environ, BLOOD_TOOLCHAIN_AUTO='0', BLOOD_OFFLINE='1')
    subprocess.run(['blood', 'build', 'vstd', '--release', '--emit', 'cdylib', '-o', out], cwd=HERE/'vstd', env=env, check=True,
                   stdout=subprocess.DEVNULL)
    print(subprocess.run(['blood', '--version'], env=env, capture_output=True, text=True).stdout.strip())
    return ctypes.CDLL(str(out))


def call(name, *args, out=0):
    """Bytes go as pointer and length, (number, type) as such; the answer and what was written."""
    a = []
    for x in args:
        a += [ctypes.c_char_p(x), ctypes.c_size_t(len(x))] if isinstance(x, bytes) else [x[1](x[0])]
    room = ctypes.create_string_buffer(max(out, 1))
    if name != 'ed25519':
        a += [room, ctypes.c_size_t(out)]
    f = getattr(LIB, 'vstd_' + name)
    f.restype = ctypes.c_int64
    return f(*a), room.raw[:out]


u32 = lambda n: (n, ctypes.c_uint32)
u64 = lambda n: (n, ctypes.c_uint64)
counts, wrong = Counter(), []


def expect(kind, case, got, want):
    counts[kind] += 1
    if ONE and counts[kind] % ONE == 0:
        want = (want[0], bytes([want[1][0] ^ 1]) + want[1][1:]) if want[1] else (3 - want[0], want[1])
    if got != want:
        wrong.append(f'{kind} {case}: {got[0]}, not {want[0]}' if got[0] != want[0] else f'{kind} {case}: the bytes')


def cases(name):
    d = json.loads((VECTORS/f'{name}_test.json').read_text())
    n = 0
    for g in d['testGroups']:
        for t in g['tests']:
            n += 1
            yield g, t, lambda k, t=t: bytes.fromhex(t[k])
    assert n == d['numberOfTests']


def wycheproof():
    for g, t, h in cases('chacha20_poly1305'):
        nonce, plain, sealed = h('iv'), h('msg'), h('ct') + h('tag')
        if len(nonce) != 12:
            counts['ChaCha20-Poly1305, a nonce that is not 12 bytes: the type refuses it'] += 1
            continue
        good = t['result'] == 'valid'
        # What is refused leaves zeros.
        expect('ChaCha20-Poly1305 open', t['tcId'], call('open', h('key'), nonce, h('aad'), sealed, out=len(plain)),
               (1, plain) if good else (2, bytes(len(plain))))
        if good:
            expect('ChaCha20-Poly1305 seal', t['tcId'], call('seal', h('key'), nonce, h('aad'), plain, out=len(sealed)), (1, sealed))
    for g, t, h in cases('aes_gcm'):
        plain, sealed = h('msg'), h('ct') + h('tag')
        good = t['result'] == 'valid' and g['ivSize'] == 96 and g['keySize'] in (128, 256)
        kind = 'AES-GCM' if g['ivSize'] == 96 and g['keySize'] in (128, 256) else 'AES-GCM, 192-bit key or another nonce: refused'
        got = call('gcm', u32(1), h('key'), h('iv'), h('aad'), sealed, out=len(plain))
        expect(kind + ' open', t['tcId'], got, (1, plain) if good else (2, bytes(len(plain))))
        if good:
            expect(kind + ' seal', t['tcId'], call('gcm', u32(0), h('key'), h('iv'), h('aad'), plain, out=len(sealed)), (1, sealed))
    for op, name in ((1, 'sha1'), (2, 'sha256'), (3, 'sha384'), (4, 'sha512')):
        for g, t, h in cases('hmac_' + name):
            r, mac = call('hmac', u32(op), h('key'), h('msg'), out=hashlib.new(name).digest_size)
            tag = h('tag')
            same = mac[:len(tag)] == tag
            expect(f'HMAC-{name.upper()}', t['tcId'], (r if same else 2, b''), (1 if t['result'] == 'valid' else 2, b''))
    for g, t, h in cases('hkdf_sha256'):
        good = t['result'] == 'valid'
        n = t['size']
        got = call('hkdf', h('salt'), h('ikm'), h('info'), out=n)
        expect('HKDF-SHA256', t['tcId'], got, (1, h('okm')) if good else (2, bytes(n)))
    for g, t, h in cases('pbkdf2_hmacsha256'):
        assert t['result'] == 'valid'
        expect('PBKDF2-HMAC-SHA256', t['tcId'], call('pbkdf2', h('password'), h('salt'), u32(t['iterationCount']), out=t['dkLen']), (1, h('dk')))
    for g, t, h in cases('x25519'):
        shared = h('shared')
        # An all-zero answer is refused: RFC 7748 leaves that to the caller, and std does it.
        expect('X25519', t['tcId'], call('x25519', h('private'), h('public'), out=32), (1, shared) if any(shared) else (2, bytes(32)))
    for g, t, h in cases('ed25519'):
        key = bytes.fromhex(g['publicKey']['pk'])
        expect('Ed25519 verify', t['tcId'], call('ed25519', key, h('msg'), h('sig')), (1 if t['result'] == 'valid' else 2, b''))


def hashes():
    r = random.Random(20261230)
    names = ['sha1', 'sha256', 'sha384', 'sha512', 'sha3_256', 'sha3_512', 'shake_128', 'shake_256']
    for op, name in enumerate(names, 1):
        # Every length over four blocks of the widest, then long ones; the parts cut anywhere.
        for n in list(range(0, 700)) + [r.randrange(700, 100000) for _ in range(50)]:
            data = r.randbytes(n)
            h = hashlib.new(name, data)
            size = r.choice([1, 16, 32, 64, 167, 168, 169, 500]) if name.startswith('shake') else h.digest_size
            want = h.digest(size) if name.startswith('shake') else h.digest()
            expect(name.upper(), n, call('hash', u32(op), data, u64(r.randrange(n + 1)), out=size), (1, want))
    for op, name in enumerate(names[:4], 1):
        for n in range(0, 300):
            key, data = r.randbytes(n), r.randbytes(r.randrange(400))
            size = hashlib.new(name).digest_size
            expect(f'HMAC-{name.upper()}, keys of 0 to 299 bytes', n, call('hmac', u32(op), key, data, out=size), (1, hmac.digest(key, data, name)))
    for n in range(300):
        password, salt, rounds = r.randbytes(n % 150), r.randbytes(r.randrange(80)), r.randrange(1, 40)
        size = r.randrange(1, 100)
        expect('PBKDF2, against hashlib', n, call('pbkdf2', password, salt, u32(rounds), out=size),
               (1, hashlib.pbkdf2_hmac('sha256', password, salt, rounds, size)))


fetch()
LIB = build()
wycheproof()
hashes()
for k, n in counts.items():
    print(f'{n:6}  {k}')
print(f'{sum(counts.values())} cases, {len(wrong)} wrong')
for w in wrong[:20]:
    print('  ' + w)
sys.exit(bool(wrong))
