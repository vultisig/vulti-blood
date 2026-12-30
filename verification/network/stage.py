"""Build temporary slices of the selected checkout, never edit Vulti."""
from pathlib import Path
import sys

net = Path(sys.argv[1]) / "blood/net"
out = Path(sys.argv[2])
if out.resolve() == Path(__file__).resolve().parent and out.resolve().parent.name == 'verification':
    raise SystemExit('Use a scratch workspace')
def read(name):
    return (net / (name + '.blood')).read_text()

def between(src, start, end):
    if src.count(start) != 1:
        raise ValueError(start)
    i = src.index(start)
    return src[i:src.index(end, i + len(start))]

def emit(label, *pieces):
    (out / (label + '_source.blood')).write_text('namespace vpnetwork\n\n' + '\n'.join(pieces))

record = read('tls/record')
types = read('tls/types')
emit('tls',
     between(types, '@derive(Eq, Show, Copy)\npub enum Rule {', '\n}'+ '\n') + '\n}',
     between(types, '@derive(Eq, Show, Copy)\npub struct RuleBroken', '/// A host'),
     between(types, '@derive(Eq, Show, Copy)\npub enum RecordKind', '/// Who the client'),
     between(read('tls/bytes'), 'priv fn be16(', '\n\n'),
     between(record, 'pub const RECORD_HEADER_LEN', '/// The bound AFTER'),
     between(record, '@derive(Eq, Show, Copy)\npub enum Frame', '/// One direction'))
rx = read('iroh/quic/received')
emit('quic',
     between(read('iroh/quic/frame'), '@derive(Copy, Eq, Show)\npriv struct AckRange {', '\n\n'),
     read('iroh/quic/rtt').split('/// `t` plus `d`')[1].split('\n', 1)[1],
     between(rx, 'priv const MAX_RECEIVED_RANGES', '/// Appends an ACK frame'),
     rx[rx.index('priv fn forget_received'):])
held = read('iroh/relay/held')
emit('iroh', held[held.index('priv const HELD_MOST'):])
wg = read('wireguard/replay')
emit('wireguard', wg[wg.index('const BLOCKS'):])
tc = read('tailcat/node')
emit('tailcat', between(tc, 'const MEOW:', '\n'), between(tc, 'const HELLO_LEN:', '\n'),
     between(tc, 'fn is_meow(', '\n'),
     '''struct Gate { server: bool, welcome: Vec<[u8; 32]>, reached: bool = false }
fn gate(mut n: Gate, from: [u8; 32], d: [u8]) {''',
     between(tc, '    if n.server && is_meow(d, 1) {', '        let known = by_key'),
     '        n.reached = true\n    }\n}')
relay = out / 'relay'
relay.mkdir(exist_ok=True)
for name in ('frames', 'client', 'websocket', 'url'):
    body = read('iroh/relay/' + name)
    (relay / (name + '.blood')).write_text(body.replace('namespace iroh_relay', 'namespace vpnetwork.relay'))
emit('derp', between(read('derp/client'), 'fn token_byte(', '\n/// A client for one connection.'))
