from pathlib import Path
import json
reference=json.loads((Path(__file__).resolve().parents[1]/"reference/vulti.json").read_text())["post"]
import sys
root,out=map(Path,sys.argv[1:])
pkg=out/'apps/vproof'
def get(file,*prefixes):
    lines=(root/'blood'/file).read_text().splitlines()
    for prefix in prefixes:
        line,=[s for s in lines if s.startswith(prefix)]
        yield line
body=['namespace vproof',
    *get('cosign/cosign.blood','pub const FIRST:','pub const LAST:','pub fn is_cosigner('),
    *get('ui_app/core/adding.blood','fn third('),
    *get('actlog/sjson.blood','fn no_room('),
    *get('vaults/cryp.blood','pub const XCHACHA_OVERHEAD:'),
    *get('vaults/vaults.blood','pub const BUCKET:', 'pub fn sealed_len(')]
(pkg/'body.blood').write_text('\n'.join(body).replace('vaults.cryp.XCHACHA_OVERHEAD','XCHACHA_OVERHEAD')+'\n')
for name, args, pre, ret, post in [
    ('is_cosigner','id: u8','','bool',reference['is_cosigner']),
    ('third','a: u8, b: u8','a >= 1 && a <= 3 && b >= 1 && b <= 3 && a != b','u8','ret >= 1 && ret <= 3 && ret != a && ret != b'),
    ('no_room','x: u64, d: u64','d <= 9','bool','ret == (x > (18446744073709551615 - d) / 10)'),
    ('sealed_len','n: u64','n <= 4294967295','u64','ret == 40 + 4096 * (1 + (n + 3) / 4096)'),
]:
    p=f'priv fn {name}_pre({args}) -> bool {{ {pre} }}' if pre else ''
    attr=f'pre: {name}_pre, ' if pre else ''
    (pkg/'specs'/(name+'_spec.blood')).write_text(f'''namespace vproof
{p}
priv fn {name}_post({args}, ret: {ret}) -> bool {{ {post} }}
@derive(Copy)
@verify.Contract(target: {name}, {attr}post: {name}_post, total: true)
priv struct {name.title().replace('_','')}Spec {{}}
''')
