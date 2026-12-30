"""Full u8 domain DERP classifiers, no modification to the bodies."""
from pathlib import Path
import sys,shutil
root,out=map(Path,sys.argv[1:3])
dst=out/'apps/vproof'
spec=dst/'specs'
spec.mkdir(parents=True)
shutil.copyfile(Path(__file__).resolve().parents[1]/'time/package.blood',dst/'package.blood')
src=(root/'blood/net/derp/client.blood').read_text()
body=['namespace vproof']
for name,law in [
    ('host_byte','(b > 96 && b < 123) || (b > 64 && b < 91) || (b > 47 && b < 58) || b == 46 || b == 45 || b == 95 || b == 58 || b == 91 || b == 93'),
    ('token_byte','(b > 96 && b < 123) || (b > 64 && b < 91) || (b > 47 && b < 58) || b == 33 || (b > 34 && b < 40) || b == 42 || b == 43 || b == 45 || b == 46 || (b > 93 && b < 97) || b == 124 || b == 126')]:
    if name != sys.argv[3]: continue
    i=src.index('fn '+name+'(')
    body.append(src[i:src.index('\n}',i)+2])
    ranges=[(97,122),(65,90),(48,57)]
    tests=[(25,46),(27,45),(29,95),(31,58),(33,91),(35,93)]
    if name=='token_byte':
        ranges.extend([(35,39),(94,96)])
        tests=[(25,33),(35,42),(37,43),(39,45),(41,46),(51,124),(53,126)]
    neg=' && '.join([f'(b < {lo} || b > {hi})' for lo,hi in ranges]+[f'b != {n}' for _,n in tests])
    (spec/(name+'_spec.blood')).write_text(f'''namespace vproof
priv fn {name}_post(b: u8, ret: bool) -> bool {{ if ret {{ {law} }} else {{ {neg} }} }}
@derive(Copy)
@verify.Contract(target: {name}, post: {name}_post, total: true)
priv struct {name.title().replace('_','')}Spec {{}}
''')
(dst/'body.blood').write_text('\n'.join(body)+'\n')

proof=dst/'proofs'
proof.mkdir()
for name, traces, tests in [
 ('host_byte',[(194,'LRR'),(219,'LLR')],[(25,46),(27,45),(29,95),(31,58),(33,91),(35,93)]),
 ('token_byte',[(727,'RRRRR'),(1425,'LLLRL')],[(25,33),(35,42),(37,43),(39,45),(41,46),(51,124),(53,126)])]:
    if name != sys.argv[3]: continue
    scripts=[]
    for target,sides in traces:
        terms=['left; omega' if c=='L' else 'right; omega' for c in sides]
        terms.extend(f'exact (Blood.Arith.nat_ne_of_beq_false b {n} br_bb{bb}_f)' for bb,n in tests)
        acc=terms[0]
        for t in terms[1:]: acc=f'split {{ {acc}; {t} }}'
        scripts.append(f'goal vproof.{name}.returns_{target} {{ intro b; intros; unfold [Specs.vproof.{name}.post]; right; split {{ auto; {acc} }} }}')
    (proof/(name+'.proof')).write_text('\n'.join(scripts)+'\n')
