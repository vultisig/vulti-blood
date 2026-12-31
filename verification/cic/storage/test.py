from pathlib import Path
import sys,shutil,hashlib
root,out=map(Path,sys.argv[1:])
core=root/'blood/ui_app/core'
shutil.copytree(Path(__file__).parent/'fixtures',out/'app')
(out/'workspace.blood').write_text('Workspace { members: ["app"] }\n')
def select(file,*prefixes):
    lines=(core/(file+'.blood')).read_text().splitlines()
    chosen=[]
    for prefix in prefixes:
        # A name ending in '?' may be absent: the source from before a mend has no such function.
        found=[i for i,s in enumerate(lines) if s.startswith(prefix.rstrip('?'))]
        # A function the app has since made public is the same function.
        if not found: found=[i for i,s in enumerate(lines) if s.startswith('pub '+prefix.rstrip('?'))]
        if not found and prefix.endswith('?'): continue
        prefix=prefix.rstrip('?')
        i,=found
        end=lines.index('}',i) if lines[i].endswith('{') or prefix=='pub struct Sealed ' else i
        chosen.extend(lines[i:end+1])
    body='\n'.join(chosen)+'\n'
    print(file+'.blood', 'selected declarations SHA256',hashlib.sha256(body.encode()).hexdigest(),flush=True)
    return body
def write(file,body):
    (out/'app'/(file+'.blood')).write_text('namespace app.'+file+'\n'+body)
write('device',select('device','pub fn again('))
write('places',select('places','pub const AMONG:', 'pub const AFTER:', 'pub const UNREAD_SAID:?', 'pub const HAD:?', 'pub fn mark_had(?')+'pub fn even() {}\n')
write('beside',select('beside','pub const LOG:')+'''pub fn clear() {}
pub fn is_main(s: app.stored.Stored) -> bool { true }
''')
code=select('stored','pub struct OnDisk ', 'fn mark_of(', 'fn prepare(', 'fn unwritten(', 'fn unread(?', 'const WRITING:', 'fn Stored.remove_held(?', 'fn level(?', 'fn round(', 'fn after(', 'fn same_again(', 'pub const TAKEN:?', 'fn newer_in_slot(', 'pub fn Stored.save(', 'pub fn Stored.saved_with(', 'pub struct Sealed ', 'pub fn Stored.sealed(', 'fn write_held(', 'fn body(', 'pub const MAIN:', 'pub const ROSTER:', 'pub const NO_VAULT:', 'pub fn Stored.is_main(', 'pub fn Stored.remove(')
code=code.replace('key_shares.', 'app.rng.')
line,=[x for x in code.splitlines() if 'vb_mac_vault_log_to_bytes' in x]
code=code.replace(line,'    let log: Vec<u8> = []')
write('stored',code)
