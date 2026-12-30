"""Pin source files and isolate WireGuard's receive replay decisions."""
from pathlib import Path
import os, re, sys, json, hashlib, shutil
root,out=map(Path,sys.argv[1:])
here=Path(__file__).resolve().parent
base=root/'blood/net/wireguard'
version='v0.0.0-20261117232807-a1800e9c5305'
mod=Path(os.environ.get('GOMODCACHE',Path(os.environ.get('GOPATH',Path.home()/'go'))/'pkg/mod'))
go=Path(os.environ.get('WIREGUARD_GO_SRC',mod/'github.com/tailscale'/('wireguard-go@'+version)))
def guard(ok):
    if not ok: sys.exit('unexpected replay source')
def line(prefix,src):
    value,=[l.strip() for l in src.splitlines() if l.strip().startswith(prefix)]
    return value
def one(pattern,src):
    value,=re.findall(pattern,src)
    return value
def hashes(src,names):
    return {name:hashlib.sha256((src/name).read_bytes()).hexdigest() for name in names}
pins=dict(revision='a1800e9c5305c94f5e6b13a0d279bde30fe70bf8',version=version,
    blood=hashes(base,['replay.blood','tunnel.blood']),
    go=hashes(go,['replay/replay.go','device/receive.go','device/constants.go']))
guard(pins == json.loads((here/"pins.json").read_text()))
w=(base/'replay.blood').read_text()
t=(base/'tunnel.blood').read_text()
g=(go/'replay/replay.go').read_text()
c=(go/'device/constants.go').read_text()
rx=(go/'device/receive.go').read_text()
guard(t.index('chacha20_poly1305_open(') < t.index('if !ok { return }',t.index('chacha20_poly1305_open(')) < t.index('seen.take(counter, REJECT_AFTER_MESSAGES)') < t.index('let first = t.coming'))
guard(rx.index('receive.Open(')<rx.index('elem.packet = nil',rx.index('receive.Open('))<rx.index('if elem.packet == nil {',rx.index('receive.Open('))<rx.index('replayFilter.ValidateCounter(elem.counter, RejectAfterMessages)')<rx.index('peer.ReceivedWithKeypair(elem.keypair)'))
guard('if keypair.created.Add(RejectAfterTime).Before(time.Now())' in rx)
guard('if since(now, t.pairs[i].created) > REJECT_AFTER_TIME { return }' in t)
shift=int(one(r'blockBitLog\s+= (\d+)',g))
blocks=1<<int(one(r'ringBlocks\s+= 1 << (\d+)',g))
guard('windowSize  = (ringBlocks - 1) * blockBits' in g)
window=(blocks-1)*(1<<shift)
a,b=map(int,one(r'RejectAfterMessages\s+= \(1 << (\d+)\) - \(1 << (\d+)\) - 1',c))
limit=(1<<a)-(1<<b)-1
age=int(one(r'RejectAfterTime\s+= time.Second \* (\d+)',c))*1000
guard('counter >= limit' in g and 'f.last-counter > windowSize' in g)
guard('if counter >= limit { return false }' in w and 'w.last - counter > WINDOW' in w)
guard('return old != new' in g and 'new := old | 1<<indexBit' in g)
guard('let fresh = w.ring[at] & bit == 0' in w and 'w.ring[at] = w.ring[at] | bit' in w)
guard('for i in 0..ahead { w.ring[(current + 1 + i) & (BLOCKS - 1)] = 0 }' in w)
guard('let ahead = std.num.min(block - current, BLOCKS)' in w and 'for i in 0..BLOCKS { w.ring[i] = 0 }' in w)
guard('for i := current + 1; i <= current+diff; i++' in g and 'f.ring[i&blockMask] = 0' in g)
guard('if diff > ringBlocks' in g and 'diff = ringBlocks' in g and 'f.ring[0] = 0' in g)
guard('indexBlock := counter >> blockBitLog' in g and 'indexBit := counter & bitMask' in g)
guard('indexBlock &= blockMask' in g and 't.pairs[i].seen.reset()' in t)
body=['namespace vproof',line('const BLOCKS:',w),line('pub const WINDOW:',w),line('const REJECT_AFTER_MESSAGES:',t),line('pub const REJECT_AFTER_TIME:',t),line('fn since(',t)]
body.extend([f'const GO_WINDOW: u64 = {window}',f'const GO_LIMIT: u64 = {limit}',f'const GO_AGE: u64 = {age}',f'const GO_BLOCKS: u64 = {blocks}'])
for name,args,expr in [('block','counter',line('let block = ',w)),('slot','block',line('let at = ',w)),('mask','counter',line('let bit = ',w))]:
    body.append('fn '+name+'('+args+': u64) -> u64 { '+expr.split(' = ')[1]+' }')
body.append('fn offset(counter: u64) -> u64 { '+one(r'1u64 << \((counter & \d+)\)',w)+' }')
body.append((here/'model.blood').read_text())
dst=out/'apps/vproof'
for folder in ('specs','proofs'): (dst/folder).mkdir(parents=True,exist_ok=True)
for path in ('package.blood','specs/replay_spec.blood','proofs/replay.proof'):
    shutil.copyfile(here/Path(path).name,dst/path)
(dst/'body.blood').write_text('\n'.join(body)+'\n')
if (out/'replay').is_dir():
    shutil.copyfile(go/'replay/replay.go',out/'replay/replay.go')
    shutil.copyfile(base/'replay.blood',out/'filter/replay.blood')
