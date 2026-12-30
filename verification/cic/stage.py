from pathlib import Path
import json
reference=json.loads((Path(__file__).resolve().parents[1]/"reference/vulti.json").read_text())["post"]
import sys
root,out=map(Path,sys.argv[1:])
spec=out/'apps/vproof/specs'
spec.mkdir(parents=True,exist_ok=True)
(spec.parent/'package.blood').write_text('''Package {
    name: "vproof"
    caps: []
    test_deps: [Dep { name: "verify" }]
    batches: [
        Batch { name: "vproof", include: ["apps/vproof/body.blood"] }
        Batch { name: "specs", marks: [.Test, .Leaf], include: ["apps/vproof/specs/*_spec.blood"] }
    ]
}
''')
body=['namespace vproof']
def extract(file,*names):
    lines=(root/'blood'/file).read_text().splitlines()
    for name in names:
        line,=[s for s in lines if s.startswith(name)]
        body.append(line)
extract('ui_app/core/autolock.blood','pub const AFTER:', 'pub const ASK:', 'pub fn due(')
extract('emergency/emergency.blood','pub const EMERGENCY_ID:', 'pub const SPARE_ID:', 'pub fn is_key_id(')
extract('net/wireguard/tunnel.blood','fn since(')
extract('net/iroh/quic/aes.blood','priv fn aes_schedule_len(')
(spec.parent/'body.blood').write_text('\n'.join(body)+'\n')
for name, contract in {
'due': '(idle: u64, flow: bool, ask: bool, ret: bool) -> bool { ret == (!flow && idle > 900000 && (!ask || idle > 1500000)) }',
'is_key_id': '(id: u8, ret: bool) -> bool { '+reference['is_key_id']+' }',
'since': '(now: u64, then: u64, ret: u64) -> bool { if now <= then { ret == 0 } else { ret == now - then } }',
'aes_schedule_len': '(key_len: u64, ret: u64) -> bool { if key_len == 16 { ret == 176 } else { ret == 240 } }',
}.items():
    pre='priv fn valid_len(n: u64) -> bool { n == 16 || n == 32 }' if name=='aes_schedule_len' else ''
    attr='pre: valid_len, ' if pre else ''
    (spec/(name+'_spec.blood')).write_text(f'''namespace vproof
{pre}
priv fn {name}_post{contract}
@derive(Copy)
@verify.Contract(target: {name}, {attr}post: {name}_post, total: true)
priv struct {name.title().replace('_','')}Spec {{}}
''')
