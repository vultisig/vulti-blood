"""Exercise the actual prepare routine with synthetic entropy and an in-memory slot list."""
import hashlib,shutil,sys,subprocess,tempfile
from pathlib import Path
root=Path(sys.argv[1]).resolve()
here=Path(__file__).resolve().parent
original='--before' in sys.argv
file='blood/ui_app/core/stored.blood'
if original:
    src=subprocess.check_output(['git','-C',str(root),'show','cd545c3bd263a3bec53af2f5b44d7a98352ec5ff:'+file]).decode()
    expected='556e0aadbdfed06e41e1b84d35d70eb5c89f66fdd495efdf427e70d48418dfa2'
else:
    src=(root/file).read_text()
    expected=next(row.split()[0] for row in (here/'sources.sha256').read_text().splitlines() if row.endswith(file))
if hashlib.sha256(src.encode()).hexdigest()!=expected:
    raise ValueError('stored.blood changed')

start=src.index('fn prepare()')
body=src[start:src.index('\n}',start)+2]
print('prepare SHA-256',hashlib.sha256(body.encode()).hexdigest(),flush=True)
with tempfile.TemporaryDirectory() as w:
    pkg=Path(w)/'app'
    pkg.mkdir()
    (pkg.parent/'workspace.blood').write_text('Workspace { members: ["app"] }\n')
    for name in ['call.blood','rng.blood','package.blood']:
        shutil.copyfile(here.parent/'storage/fixtures'/name,pkg/name)
    for name in ['memory.blood','prepare_tests.blood']:
        text=(here/name).read_text()
        if original:
            text=text.replace('if stop < 5','if stop == 0').replace('underfilled == 0','underfilled == 196')
        (pkg/name).write_text(text)
    (pkg/'stored.blood').write_text('namespace app.stored\n'+body.replace('key_shares.','app.rng.')+'\n')
    subprocess.run(['blood','check','app'],cwd=w,check=True)
    subprocess.run(['blood','test','app'],cwd=w,check=True)
    print(f'392 schedules checked, {196 if original else 0} underfilled after a successful retry')
