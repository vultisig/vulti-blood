"""Additional ML-KEM coefficient widths used by ML-KEM-1024."""
from pathlib import Path
import sys, shutil
root, out=map(Path,sys.argv[1:])
here=Path(__file__).resolve().parent
pkg=out/'apps/vproof'
(pkg/'specs').mkdir(parents=True)
(pkg/'proofs').mkdir()
shutil.copyfile(here.parent/'time/package.blood',pkg/'package.blood')
for name in ('compress','decompress'):
    shutil.copyfile(here/(name+'.proof'),pkg/'proofs'/(name+'.proof'))
shutil.copyfile(here/'codec_spec.blood',pkg/'specs/codec_spec.blood')
def take(path):
    src=path.read_text()
    result=[]
    for name in ['compress','decompress']:
        i=src.index('@inline(always)\n@overflow(wrap)\nfn '+name+'(')
        result.append(src[i:src.index('\n}',i)+2])
    return '\n'.join(result)
body=take(root/'blood/mlkem/poly.blood')
for path in ['vault/mlkem_poly','seal3/mlkem_poly','pairing/mlkem_poly','vault3/mlkem_poly','sync/v_mlkem_poly']:
    if take(root/'blood'/(path+'.blood'))!=body: raise ValueError(path+' differs')
(pkg/'body.blood').write_text('namespace vproof\n'+body+'\n')
