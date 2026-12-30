from pathlib import Path
import sys,shutil,subprocess,tempfile,os,hashlib,re
root,out = map(Path,sys.argv[1:])
here=Path(__file__).resolve().parent
# Reuse the Rust group::check_ids and nine exact bitmap source guards.
with tempfile.TemporaryDirectory() as tmp:
    subprocess.run([sys.executable,here.parent/'ids/stage.py',root,tmp],check=True,stdout=subprocess.DEVNULL)
pin='3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8'
if f'rev = "{pin}"' not in (root/'harness-unlock/Cargo.toml').read_text():
    raise ValueError('unlock pin changed')
rust=Path(os.environ.get("VULTI_RUST") or sys.exit("Set VULTI_RUST to a clone of github.com/vultisig/vulti that holds 3f6bfc16"))
raw=subprocess.check_output(['git','-C',rust,'show',pin+':crates/vulti-core/src/unlock.rs'])
if hashlib.sha256(raw).hexdigest()!='e0f62d5e86c0e03a0ef4db3298b2a4297940bf91571f9ab6497cbe8e6dfa54f4':
    raise ValueError('review Rust unlock.rs')
pos=0
for phrase in ['pub fn combine<','let need = public.threshold as usize;', 'if partials.len() < need {',
               'return Err(Error::NotEnoughDevices','let used = &partials[..need];',
               'let ids: Vec<DeviceId> = used.iter().map(|p| p.id).collect();','check_ids(&ids)?;']:
    pos=raw.decode().index(phrase,pos)+len(phrase)
for path in ['unlock/unlock_ed','unlock/unlock_p256','unlock/unlock_p384','sync/v_unlock_p384','vault/unlock_p384']:
    source=(root/'blood'/(path+'.blood')).read_text().split('pub fn combine(')[1]
    block=source[source.index('    let need ='):source.index('.check_ids(ids)?')]
    expected="""    let need = public.threshold.to_u64()
    if partials.len() < need { fail .NotEnoughDevices { need, have: partials.len() } }
    let ids: Vec<u8> = Vec.with_capacity(need)
    for i in 0..need { ids.push(partials[i].id) }
    """
    if not block.startswith(expected) or block[len(expected):] not in ('unlock.shares','vault.shares','sync.vault.shares'):
        raise ValueError(path)
gate=block[:block.index('    let ids:')].replace('public.threshold','threshold').replace(
    'fail .NotEnoughDevices { need, have: partials.len() }','return false')
dst=out/'apps/vproof'
(dst/'proofs').mkdir(parents=True)
(dst/'specs').mkdir()
for src,target in [('package.blood','package.blood'),('ids.proof','proofs/ids.proof')]:
    shutil.copyfile(here/src,dst/target)
(dst/'body.blood').write_text("""namespace vproof
fn enough(partials: [u8], threshold: u8) -> bool {
""" + gate + """
    true
}
""")
(dst/'specs/th_spec.blood').write_text("""namespace vproof
priv fn quorum(partials: [u8], threshold: u8, ret: bool) -> bool { ret == (threshold.to_u64() <= partials.len()) }
@derive(Copy)
@verify.Contract(target: enough, post: quorum, total: true)
priv struct QuorumSpec {}
""")
scan=dst/'proofs/scan.proof'
subprocess.run([sys.executable,here/'generate.py',scan],check=True)
if scan.read_bytes()!=(here/'scan.proof').read_bytes():
    raise ValueError('review generated bitmap theorem statements')
src=(root/'blood/shares/error.blood').read_text()
body=src[src.index('        if seen[at]'):].split('\n    }')[0]
body=body.replace('seen[at]','word').replace('fail .BadDeviceId','return (false, word)')
with (dst/'body.blood').open('a') as stream:
    stream.write('''
fn probe(seen: u64, bit: u64) -> (bool,u64) {
    let word = seen
''' + body + '''
    (true, word)
}
fn take_id(partials: [u8], threshold: u8, i: u64) -> u8 {
    partials[i]
}
''')
with (dst/'specs/th_spec.blood').open('a') as stream:
    stream.write('''
priv fn update(seen: u64, bit: u64, ret: (bool,u64)) -> bool {
    if seen & bit == 0 { ret.0 && ret.1 == (seen | bit) } else { !ret.0 && ret.1 == seen }
}
@derive(Copy)
@verify.Contract(target: probe, post: update, total: true)
priv struct ProbeSpec {}
priv fn used(partials: [u8], threshold: u8, i: u64) -> bool {
    threshold.to_u64() <= partials.len() && i < threshold.to_u64()
}
priv fn identifier(partials: [u8], threshold: u8, i: u64, ret: u8) -> bool { ret == partials[i] }
@derive(Copy)
@verify.Contract(target: take_id, pre: used, post: identifier, total: true)
priv struct TakeSpec {}
''')
