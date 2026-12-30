"""Project the per-entry decisions, keeping the source boolean expressions."""
from pathlib import Path
import sys,shutil
root,out=map(Path,sys.argv[1:])
dst=out/'apps/vproof'
spec=dst/'specs'
spec.mkdir(parents=True)
shutil.copyfile(Path(__file__).resolve().parents[1]/'time/package.blood',dst/'package.blood')
session=(root/'blood/ui_app/core/session.blood').read_text()
mac=(root/'mac/blood-ffi/reconcile.blood').read_text()
def between(text,start,end):
    if text.count(start)!=1: raise ValueError('changed decision: '+start)
    a=text.index(start)+len(start)
    return text[a:text.index(end,a)]
screen=between(session,'for e in c.entries { if ', ' { n += 1 } }')
wire=between(session,'for e in o.contents.entries { if state.shown.contains(e.id) && ', ' { wanted += 1 } }')
send=between(session,'for e in o.contents.entries {\n        if !state.shown.contains(e.id) || ', ' { continue }')
mac_ok=between(mac,'fn copied(w: vault.entry.Entry) -> bool { ', ' }')
body=['namespace vproof']
def project(expr):
    return expr.replace('d.shown.contains(e.id)','shown').replace('e.deleted','deleted').replace('w.deleted','deleted').replace('e.file.is_none()', 'absent').replace('w.file.is_none()', 'absent').replace('e.file.is_some()', '!absent')
args='shown: bool, deleted: bool, absent: bool'
def contract(name,expr,law,params=args):
    body.append(f'fn {name}({params}) -> bool {{ {expr} }}')
    (spec/(name+'_spec.blood')).write_text(f'''namespace vproof
priv fn {name}_post({params}, ret: bool) -> bool {{ {law} }}
@derive(Copy)
@verify.Contract(target: {name}, post: {name}_post, total: true)
priv struct {name.title()}Spec {{}}
''')
rule='ret == (shown && absent && !deleted)'
contract('displayed',project(screen),rule)
contract('counted',project('shown && '+wire),rule)
contract('emitted',project('!(!shown || '+send+')'),rule)
contract('copyable',project(mac_ok),'ret == (absent && !deleted)','deleted: bool, absent: bool')
contract('consistent','''let a = displayed(shown,deleted,absent)
    let b = counted(shown,deleted,absent)
    let c = emitted(shown,deleted,absent)
    let d = copyable(deleted,absent)
    if a { b && c && shown && d } else { !b && !c && !(shown && d) }''','ret == true')
(dst/'body.blood').write_text('\n'.join(body)+'\n')
