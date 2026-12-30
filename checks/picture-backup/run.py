#!/usr/bin/env python3
"""A backup that opens with the picture alone (decision 81), by the library itself: made, opened, and refused.

    python3 checks/picture-backup/run.py <folder of mac/blood-ffi/build.sh -o> [folder for files that released cores read]

A one-device vault as the app makes it, its picture hidden in a gallery picture and read back. Test vaults only.
Says each thing it tried; fails for the first that is not as it must be. `broken.sh` shows that it can fail."""
import ctypes, struct, subprocess, sys, tempfile
from pathlib import Path

lib = Path(sys.argv[1])
out_dir = Path(sys.argv[2]) if len(sys.argv) > 2 else None
tmp = tempfile.TemporaryDirectory()
so = Path(tmp.name)/'lib.so'
names = (lib/'exported').read_text().split()
subprocess.run(['cc', '-shared', '-o', so, *[f'-Wl,-u,{n}' for n in names], lib/'libvulti_blood.a', '-lm', '-lpthread', '-ldl'], check=True)
L = ctypes.CDLL(str(so))
OK = b'\0'
CLOSED = -3   # mac.held.CLOSED
PASS = b'correct horse battery'


def call(f, *a, cap=1 << 18):
    args = []
    for x in a:
        args += [ctypes.c_char_p(bytes(x)), ctypes.c_size_t(len(x))] if isinstance(x, (bytes, bytearray)) else [ctypes.c_uint64(x)]
    room = ctypes.create_string_buffer(cap)
    n = getattr(L, 'vb_mac_' + f)(*args, room, ctypes.c_size_t(cap))
    return n, room.raw[:max(n, 0)]


def good(f, *a, **k):
    n, o = call(f, *a, **k)
    assert n > 0 and o[:1] == OK, (f, n, o[:120])
    return o[1:]


def new(f, *a): return struct.unpack('<Q', good(f, *a)[:8])[0]
def data(f, *a, **k): o = good(f, *a, **k); n, = struct.unpack('<I', o[:4]); return o[4:4 + n]
def put(b): return struct.pack('<I', len(b)) + b
def listed(all): return struct.pack('<I', len(all)) + b''.join(map(put, all))


def why(f, *a):
    n, o = call(f, *a)
    if n <= 0: return n
    assert o[:1] != OK, f'{f}: it was taken'
    return o[5:].decode('utf-8', 'replace') if len(o) > 5 else o[0]


said = 0
def is_(what, got, want=True):
    global said
    if got != want: sys.exit(f'WRONG  {what}: {str(got)[:200]}, not {str(want)[:200]}')
    said += 1
    print(f'  {what}')


class Vault:
    def __init__(v):
        ids = [1, 4, 5]
        s = [new('setup_session_one_device', i, b'context of this vault') for i in ids]
        d = listed([data('setup_session_dealing', x) for x in s])
        v.k = {i: new('setup_session_finalize', s[at], d, struct.pack('<I', 3) + b''.join(bytes([j]) + put(data('setup_session_share_for', x, i)) for j, x in zip(ids, s)))
               for at, i in enumerate(ids)}
        o = good('create_vault_unlocked', v.k[1])
        v.v, v.u = struct.unpack('<2Q', o[:16])
        v.decoy = new('unlocked_vault_create_decoy', v.u, v.k[1])
        v.du = new('unlocked_vault_open_decoy', v.u, v.decoy)
        v.keys(v.k)

    def keys(v, k):
        """The picture's key, and both boxes, as setup and a new key make them."""
        v.pic = new('hidden_picture_new')
        v.four, v.five = data('hidden_picture_seal', v.pic, k[4]), data('hidden_picture_seal', v.pic, k[5])
        v.boxes = v.four + v.five

    def picture(v):
        o = good('hidden_picture_hide', v.pic, call('emergency_gallery_picture', 2, 512, 384, cap=1 << 20)[1], 512, 384, cap=1 << 26)
        n, = struct.unpack('<I', o[:4]); w, h = struct.unpack('<2I', o[4 + n:12 + n])
        v.rgba = (o[4:4 + n], w, h)
        return new('emergency_key_from_picture', *v.rgba)

    def renewed(v):
        """A new code and key: the device's share and share 5 deal anew."""
        a, b = v.k[1], v.k[5]
        r = [new('reshare_session_new', x, bytes([1, 5])) for x in (a, b)]
        d = listed([data('reshare_session_dealing', x) for x in r])
        old = data('key_share_public_shares', a)
        return {m: new('new_keys_finalize', m, old, bytes([1, 5]), d, struct.pack('<I', 2) + b''.join(bytes([j]) + put(data('reshare_session_share_for', x, m)) for j, x in zip((1, 5), r))) for m in (1, 4, 5)}

    def backup(v, boxes, vault=None, u=None, share=None, now=1_790_000_000):
        log = new('vault_log_new')
        a = [u or v.u, vault or v.v, share or v.k[1], log, struct.pack('<I', 0), 0, now]
        return data('unlocked_vault_backup_header_with_keys', *a, boxes) if boxes else data('unlocked_vault_backup_header', *a)


def opens(head, picture):
    o = good('restore_with_picture', head, picture)
    four, five, vault, u = struct.unpack('<4Q', o[:32])
    good('unlocked_vault_open_backup', u, vault, head)
    return [call('key_share_device_id', x)[1][-1] for x in (four, five)]


def main():
    a, b = Vault(), Vault()
    key, other = a.picture(), b.picture()
    code = new('emergency_key_open', data('seal_emergency_code', a.k[4], a.five, PASS, b'home'), PASS)
    head, plain = a.backup(a.boxes), a.backup(b'')
    public = lambda h: h[20:20 + struct.unpack('>I', h[16:20])[0]]
    print('made and opened')
    is_('the backup and the picture open the vault: shares 4 and 5', opens(head, key), [4, 5])
    is_('what the head says it needs', data('backup_key_boxes', head), a.boxes)
    is_('the member is the last of the public part, and nothing else is changed', public(head), public(plain)[:-1] + b',"keys":["' + a.four.hex().encode() + b'","' + a.five.hex().encode() + b'"]}')
    is_('the code and the picture still open it', len(good('restore_unlock', head, code, key)), 32)
    print('the decoy')
    d = a.backup(a.boxes, a.decoy, a.du)
    is_('its backup opens with the same picture', opens(d, key), [4, 5])
    is_('its public part is as long, with the same member', (len(public(d)), public(d)[public(d).index(b',"keys"'):]), (len(public(head)), public(head)[public(head).index(b',"keys"'):]))
    print('refused')
    is_('another picture', why('restore_with_picture', head, other), 'these keys weren\'t made together')
    is_('a code where the picture belongs', why('restore_with_picture', head, code), 'these keys weren\'t made together')
    is_('a backup without boxes', why('restore_with_picture', plain, key), 'this backup needs its code')
    is_('and it says so before anything is asked', data('backup_key_boxes', plain), b'')
    mixed = b.backup(a.boxes)
    is_('another vault\'s backup with this vault\'s boxes', why('restore_with_picture', mixed, key), 'this backup is from another vault, or it was changed')
    for n in range(len(head)):
        if n > 2200 and n % 97: continue
        x = call('restore_with_picture', head[:n], key); assert x[0] > 0 and x[1][:1] != OK, n
        x = call('backup_key_boxes', head[:n]); assert x[0] > 0 and x[1][:1] != OK, n
    is_('a head cut short anywhere', True)
    at = head.index(b'"keys":["') + 9
    for i in list(range(0, 290, 7)) + [0, 1, 12, 13, 128, 129, 144]:
        for start in (at, at + 293):
            if i >= 145: continue
            x = bytearray(head); p = start + 2 * i; x[p] = ord('0') if x[p] != ord('0') else ord('1')
            assert why('restore_with_picture', bytes(x), key), (i, start)
    is_('any part of a box changed', True)
    k2 = a.renewed(); c = Vault.__new__(Vault); c.keys(k2)
    is_('boxes of two epochs', why('restore_with_picture', a.backup(a.four + data('hidden_picture_seal', a.pic, k2[5])), key), 'these keys weren\'t made together')
    for bad in (a.boxes[:-1], a.boxes + b'\0', a.four, b'\3' + a.boxes[1:], a.boxes[:145] + b'\3' + a.boxes[146:], b''):
        n, _ = call('unlocked_vault_backup_header_with_keys', a.u, a.v, a.k[1], new('vault_log_new'), struct.pack('<I', 0), 0, 1, bad)
        assert n == -1, f'a header with what are no two boxes: {n}, not -1 (0 is a trap)'
    is_('a header with what are no two boxes', True)
    is_('the decoy\'s session does not write the real vault\'s', call('unlocked_vault_backup_header_with_keys', a.du, a.v, a.k[1], new('vault_log_new'), struct.pack('<I', 0), 0, 1, a.boxes)[1][:1] != OK)
    is_('a picture that was ended', call('restore_with_picture', head, 1 << 40)[0], CLOSED)
    print('after a new key')
    later = a.backup(c.boxes, share=k2[1])
    is_('the new picture opens the later backup', opens(later, c.picture()), [4, 5])
    is_('the old picture does not, by the later backup\'s own boxes', why('restore_with_picture', later, key), 'these keys weren\'t made together')
    is_('KNOWN PRICE: the old picture opens it with an old backup\'s boxes', opens(a.backup(a.boxes, share=k2[1]), key), [4, 5])
    if out_dir:
        out_dir.mkdir(parents=True, exist_ok=True)
        for n, h in (('plain', plain), ('public-field', head), ('decoy', d)): (out_dir/f'{n}.vultibackup').write_bytes(h)
        (out_dir/'code').write_bytes(data('seal_emergency_code', a.k[4], a.five, PASS, b'home'))
        (out_dir/'picture').write_bytes(call('hidden_picture_bytes', a.pic)[1][4:])
    print(f'{said} things, all as they must be')


main()
