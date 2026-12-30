"""Bring selected implementations into a package with checked_add and saturating_add specs."""
import sys, shutil
from pathlib import Path
src, dest=map(Path,sys.argv[1:])
here=Path(__file__).resolve().parent
out=dest/'apps/vproof'
out.mkdir(parents=True)
for name in ('specs','proofs'):
    shutil.copytree(here/name,out/name)
shutil.copyfile(here/'package.blood',out/'package.blood')
def line(file,name):
    x,=[s for s in (src/'blood'/file).read_text().splitlines() if s.startswith(name)]
    return x
merged=[line(f,'pub fn after(newest:') for f in ('merge/merge.blood','sync/v_merge.blood','vault/merge.blood')]
constants=[line(f,'const LATER:') for f in ('merge/merge.blood','sync/v_merge.blood','vault/merge.blood')]
if len(set(merged))!=1 or len(set(constants))!=1:
    raise ValueError('merge copies disagree')
(out/'body.blood').write_text('\n'.join(['namespace vproof',line('sync/rules.blood','fn later('),
    constants[0], merged[0],line('net/wireguard/tunnel.blood','fn after(now:').replace('fn after(', 'fn wireguard_after(')])+'\n')
