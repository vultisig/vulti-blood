"""Stage the actual ML-KEM word function, preserving its overflow mode."""
from pathlib import Path
import shutil,sys
root,out = map(Path,sys.argv[1:])
here = Path(__file__).resolve().parent
p = out / 'apps/vproof'
p.mkdir(parents=True,exist_ok=True)
shutil.copyfile(here/'package.blood',p/'package.blood')
for name in ('proofs','specs'):
    shutil.copytree(here/name,p/name,dirs_exist_ok=True)
def take(path):
    text = path.read_text()
    start = text.index('@inline(always)\n@overflow(wrap)\nfn compress(')
    return text[start:text.index("\n}",start)+2]
body = take(root/'blood/mlkem/poly.blood')
(p/'body.blood').write_text('namespace vproof\n'+body+'\n')
for location in ['vault/mlkem_poly', 'seal3/mlkem_poly', 'pairing/mlkem_poly',
                 'vault3/mlkem_poly', 'sync/v_mlkem_poly']:
    if take(root/'blood'/(location+'.blood')) != body:
        raise ValueError('Review divergent ML-KEM implementation in '+location)
