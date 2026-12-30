"""Prove the actual preflight computations up to the subkey declaration."""
import sys,shutil
from pathlib import Path
root,out=map(Path,sys.argv[1:])
p=out/'apps/vproof'
(p/'specs').mkdir(parents=True)
shutil.copyfile(Path(__file__).resolve().parent.parent/'time/package.blood',p/'package.blood')
text=(root/'blood/xchacha/xchacha.blood').read_text()
header=text.index('@derive(Copy, Eq, Show) pub enum Error {')
body=['namespace vproof',next(l for l in text.splitlines() if l.startswith('pub const OVERHEAD:')),text[header:text.index('\n}',header)+2]]
for fn,var in [('open','sealed'),('seal','plain')]:
    i=text.index('\n',text.index('pub fn '+fn+'('))
    preflight=text[i:text.index('    let subkey:',i)]
    if preflight.count('let n =')!=1: raise ValueError('preflight changed')
    # Slice lengths are the only inputs read by these prefixes.
    preflight=preflight.replace(var+'.len()', 'size').replace('out.len()', 'room')
    body.append('fn '+fn+'_size(size: u64, room: u64) -> u64 fails { Error } {'+preflight+'    n\n}')
    if fn=='open':
        ok='size >= 40 && size <= 274877906920 && n == size - 40 && n <= room'
        bad='''.Malformed => size < 40, .TooLong => size > 274877906920,
          .Room => size >= 40 && size <= 274877906920 && room < size - 40'''
    else:
        ok='size <= 274877906880 && n == size + 40 && n <= room'
        bad='''.Malformed => false, .TooLong => size > 274877906880,
          .Room => size <= 274877906880 && room < size + 40'''
    (p/'specs'/(fn+'_spec.blood')).write_text(f'''namespace vproof
priv fn {fn}_post(size: u64, room: u64, ret: Result<u64, Error>) -> bool {{
    match ret {{
        .Ok(n) => {ok}
        .Err(e) => match e {{ {bad}, .Decrypt => false }}
    }}
}}
@derive(Copy)
@verify.Contract(target: {fn}_size, post: {fn}_post, total: true)
priv struct {fn.title()}SizeSpec {{}}
''')
(p/'body.blood').write_text('\n'.join(body)+'\n')
