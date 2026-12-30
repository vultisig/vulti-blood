"""Extract live disk-worker updates and check the lock sites using them."""
from pathlib import Path
import sys,shutil
here=Path(__file__).resolve().parent
root,out=map(Path,sys.argv[1:])
app=root/'blood/ui_app'
patient=(app/'core/patient.blood').read_text()
jobs=(app/'jobs.blood').read_text()
for source,fragments in [(patient,[
    'd.state.with_mutex { mut s => begin_job(mut s, id) }',
    'let n = d.state.with_mutex { mut s => claim(mut s, gone) }\n    if n == 0 { return .Never }',
    '''let out = d.state.with_mutex { mut s =>
                    if abandon(mut s, n) { l.with_mutex { mut x => x.out = account(x.out, false, true) } }
                    s.away
                }''',
    '''let over = d.state.with_mutex { mut s =>
        if complete(mut s, n) { l.with_mutex { mut x => x.out = account(x.out, true, false) } }
        s.over
    }''',
    'l.with_mutex { mut x => x.out != 0 }',
]),(jobs,[
    'pub const THREADS: u64 = 2',
    'fn stuck() -> bool { app.patient.is_out(late) }',
    'let stuck = Worker.stuck()',
    'if !app.patient.dispatch(stuck, job is .End { .. }) { s.jobs.push((id, move job)); continue }\n        s.out += 1\n        Worker.start(id, move job)',
])]:
    for f in fragments:
        if source.count(f)!=1: raise ValueError('Review worker routing: '+f)
dst=out/'apps/vproof'
(dst/'proofs').mkdir(parents=True,exist_ok=True)
(dst/'specs').mkdir(exist_ok=True)
shutil.copyfile(here.parent/'time/package.blood',dst/'package.blood')
decls=patient[patient.index('struct State {'):patient.index('pub fn Desk.new()')]
(dst/'body.blood').write_text('namespace vproof\n'+decls+(here/'model.blood').read_text())
shutil.copyfile(here/'worker_spec.blood',dst/'specs/worker_spec.blood')
shutil.copyfile(here/'worker.proof',dst/'proofs/worker.proof')
