"""Fail on stale inputs or missing receipts. Replay the certificates separately."""
from pathlib import Path
import hashlib, json, os, re, sys
from sweep import fingerprint
from inventory import report
here=Path(__file__).resolve().parent
root=Path(os.environ.get('VULTI_ROOT',here.parent))/'blood'
certs=here/'cic'
def require(ok, why):
    if not ok: sys.exit(why)
def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()
manifest=json.loads((here/'inputs.json').read_text())
if not any(certs.rglob('*.bproof')):
    sys.exit('The certificates are not in the tree. Run: python3 -B verification/evidence.py fetch')
for p,h in manifest.items():
    if p.startswith('verification/'):
        file=here.parent/p
    elif p.startswith('checkout/'):
        file=root.parent/p[len('checkout/'):]
    else:
        file=root/p
    require(file.is_file(),'Missing evidence or source: '+p)
    require(digest(file)==h,'Changed input or certificate: '+p)
# A bundle that pins whole sources names them in a source*.sha256 beside its stager. Those pins
# must be of this tree too, or the proof is of older code while the hashes above still agree.
for pins in sorted(certs.glob('*/source*.sha256')):
    for line in pins.read_text().splitlines():
        m=re.fullmatch(r'([0-9a-f]{64})\s+(\S+)',line)
        if not m: continue
        file=root.parent/m[2]
        if file.is_file():
            require(digest(file)==m[1],f'{pins.parent.name} pins another {m[2]}: run pin-inputs.py --since, then stagers.py')
stats=json.loads((here/'regressions.json').read_text())
for package,row in stats.items():
    require(fingerprint(root/package)==row['sha256'],'Changed package: '+package)
    require(row['check'][0]==row['test'][0]==0,'Missing regression pass: '+package)
runs=(here/'finite.log').read_text().splitlines()
results=[line for line in runs if line.startswith('ok listed=')]
require(len(results)==18 and all(' failed=0 skipped=0 refused=0' in r for r in results),'Incomplete finite test run')
def check_workflows(path):
    lines=path.read_text().splitlines()
    suites=[('lifecycle',4),('mirror',2),('recovery',2),('aead',2),('algorithms',5),('handshake',8)]
    wanted=[]
    for suite,n in suites:
        wanted.extend([f'Running {suite}',f'ok listed=0 picked={n} executed={n} passed={n} failed=0 skipped=0 refused=0'])
    require([l for l in lines if l.startswith('Running ') or 'picked=' in l]==wanted,
            'Missing or incomplete end-to-end suite')
check_workflows(here/'end-to-end.log')
network=(here/'network/regression.log').read_text().splitlines()
require(network[-1:]==['ok listed=0 picked=907 executed=907 passed=907 failed=0 skipped=0 refused=0'],
        'Missing or incomplete network regression run')
ui=(certs/'concurrent/ui25.log').read_text().splitlines()
require(ui[-2:]==['ok listed=0 picked=106 executed=106 passed=106 failed=0 skipped=0 refused=0',
                  '123 screens, 0 faults'],'Incomplete UI regression run')
for variant,count in [('-before',1),('',6)]:
    actual=(certs/f'storage/evidence/adapters{variant}.log').read_text().splitlines()
    require(actual==[f'{name} ok listed=0 picked={count} executed={count} passed={count} failed=0 skipped=0 refused=0'
                     for name in ('Lent','Files','Disks','Bad')],'Incomplete checked I/O adapter regression')
controls=(certs/'toolchain/signed-controls.log').read_text()
require('OPEN vproof.signed_bound ' in controls and 'vproof.widen_nat.unsigned_input_' in controls
        and '(@Int.sub (@Int.ofNat 0) (@Int.ofNat 3328))' in controls,'Signed domain controls missing')
drift=(certs/'toolchain/port-drift.log').read_text().splitlines()
require(len(drift)==4,'Incomplete port negative controls')
for start,target,lock in [(0,'blood_action','iroh_port/evidence/iroh_port.spec.lock'),
                          (2,'blood_apply','backup_port/evidence/backup_merge.spec.lock')]:
    locked=(certs/lock).read_text().splitlines()[1].split()[1]
    require(drift[start].startswith(f'OPEN vproof.{target} ') and
            drift[start+1].startswith(f'SPEC_LOCK root={locked} '),'Negative control drift for '+target)
bundles=set(certs.rglob('*.bproof'))
require(bundles=={here.parent/p for p in manifest if p.endswith('.bproof')},'Certificate inventory changed')
goals=0
theorems=set()
names=set()
for cert in sorted(bundles):
    for suffix in ('.log','.spec.lock','.recheck'):
        require(str(cert.with_suffix(suffix).relative_to(here.parent)) in manifest,'Unpinned receipt for '+cert.name)
    log=cert.with_suffix('.log').read_text()
    require(f'wrote .bproof ({cert.stat().st_size} B)' in log,'Wrong certificate size for '+cert.name)
    verdict=cert.with_suffix('.recheck').read_text()
    require('BOUNDARY ok=true' in log and verdict.startswith('PROOF_OK format=bproof.v1 strict=true'),cert.name)
    require(not re.search(r'^(OPEN|FAIL|ASSUMED) |skipped writing proof',log,re.M),cert.name)
    lock=cert.with_suffix('.spec.lock').read_text().splitlines()[1].split()[1]
    require('SPEC_LOCK root='+lock in log,cert.name)
    rows=re.findall(r'^PROVED (\S+) \[pCIC total\]: goals=(\d+)/(\d+) paths=(\d+)',log,re.M)
    require(rows and f': {len(rows)} target(s)' in log,cert.name)
    for name,a,b,paths in rows:
        key=(cert,name)
        require(key not in names and a==b and int(a)>0 and int(paths)>0,name)
        goals+=int(a)
        names.add(key)
    derived=re.findall(r'^THEOREM (\S+): steps=',log,re.M)
    require(len(set(derived))==len(derived),'Duplicate theorem in '+cert.name)
    theorems.update((cert,n) for n in derived)
    receipts=sum(int(a) for _,a,_,_ in rows)+len(derived)+len(re.findall(r"^LEMMA ",log,re.M))
    require(f' receipts={receipts} theorems={len(derived)} ' in log,'Wrong VC count for '+cert.name)
    if cert.stem.startswith(('make_hint_', 'backup_', 'store_')) or cert.stem in ('worker','sender','decoy_state_exchange','decoy_state_held','tls_state','mont_port','barrett_port','kem_port','tailcat_port','vault_seal','iroh_port','time','wide','mirror','concurrent','storage','der','projected','gf256','records','rounding','signed','decoy_selection','decoy_restore','decoy_predicates','decoy_mirror',
                      'decompose_zero','decompose_middle','decompose_wrap','hint','tls_wire',
                      'slot_fields','slot_history','slot_authority','slot_faults'):
        require('MODULAR_CLOSURE ok' in log and 'all proved in this run' in log,cert.name)
require((len(bundles),len(names),goals,len(theorems))==(96,567,5907,127),'Unexpected theorem coverage')
worker=certs/'worker/evidence'
mutations=(worker/'mutation.log').read_text()
require(sorted(re.findall(r'^OPEN vproof[.](\w+) ',mutations,re.M))==['account','claim','complete','dispatch'],
        'Worker negative controls changed')
require('SPEC_LOCK '+(worker/'worker.spec.lock').read_text().splitlines()[1].replace('root ','root=')+' ' in mutations,
        'Worker negative controls used another specification')
require(report(check_readme=True)==(here/'COVERAGE.md').read_text(),'Coverage inventory changed')
import makeup
require(makeup.current(here/'README.md')==makeup.text(),'README.md: the make-up of the counts is stale. Run makeup.py --write')
print(f'Sources and receipts match. {len(bundles)} bundles, {len(names)} contract checks, {goals} goals, {len(theorems)} derived theorems.')
if len(sys.argv)==1:
    print('Use cic/run.sh --replay for kernel replay.')
elif len(sys.argv)==3 and sys.argv[1]=='--workflow-log':
    check_workflows(Path(sys.argv[2]))
    print('All 23 end-to-end tests passed.')
elif len(sys.argv)==3 and sys.argv[1] in ('--replay-log','--rebuild-log'):
    actual=Path(sys.argv[2]).read_text().splitlines()
    expected=[c.with_suffix('.recheck').read_text().splitlines()[0] for c in bundles]
    require(sorted(expected)==sorted(line for line in actual if line.startswith('PROOF_OK ')),
            'Missing or changed standalone checker result')
    if sys.argv[1]=='--rebuild-log':
        def roots(lines):
            return sorted(line.split()[1] for line in lines if line.startswith('VC_LOCK root='))
        receipts=[line for c in bundles for line in c.with_suffix('.log').read_text().splitlines()]
        require(len(roots(receipts))==len(bundles) and roots(receipts)==roots(actual),
                'Missing or changed verification conditions')
    print('Run matches all stored bundles.')
else:
    sys.exit('Expected --workflow-log FILE, --replay-log FILE or --rebuild-log FILE')
