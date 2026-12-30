"""Check lock routing and stage the worker gate and the critical-section model."""
import sys,shutil
from pathlib import Path
root,out=map(Path,sys.argv[1:])
core=root/'blood/ui_app/core'
dst=out/'apps/vproof'
here=Path(__file__).resolve().parent
(dst/'specs').mkdir(parents=True)
(dst/'proofs').mkdir()
for filename in ('specs/lock_spec.blood','proofs/lock.proof'):
    shutil.copyfile(here/Path(filename).name,dst/filename)
shutil.copyfile(here.parent/'time/package.blood',dst/'package.blood')
def verify(file,parts):
    source=(core/(file+'.blood')).read_text()
    for part in parts:
        if part not in source: raise ValueError(file+' no longer contains '+part)
    return source
verify('stored',['const WRITING: str = "slots"', 'app.device.Disk.alone(WRITING)'])
verify('device',['if name == "slots" { with_slots(root, f); return }', '''    let held = (try std.sys.Fs.lock(fd, .Exclusive)) is .Ok(_)
    if held { f() }
    std.sys.Fs.close_quiet(move fd)'''])
verify('places',['if name == "slots" { app.device.with_slots(own, f); return }'])
patient=verify('patient',['if may_run(name == "slots", held) { f() }','if !entered { let _ = came(d, l, n, .Never) }'])
gate,=[x for x in patient.splitlines() if x.startswith('fn may_run(')]
(dst/'body.blood').write_text('namespace vproof\n'+gate+'''
// One serialized grant, denied request, or exit per step.
fn occupancy(active: u64, grant: bool, leave: bool) -> u64 {
    if leave { return 0 }
    if may_run(true, grant) { return active + 1 }
    active
}
''')
