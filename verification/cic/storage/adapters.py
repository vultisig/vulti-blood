"""Run original save/delete control flow through the shell checked I/O methods."""
from pathlib import Path
import subprocess, sys, tempfile, os
here=Path(__file__).resolve().parent
root=here.parents[2]
base='83943d236d5a3ed7a188cc0cc81bcbe050a864f2'
before=sys.argv[1:]==['--before']
if sys.argv[1:] and not before: raise SystemExit('expected --before or no arguments')
def source(path):
    return subprocess.check_output(['git','show',base+':'+path],cwd=root,text=True) if before else (root/path).read_text()

adapters={
    'Lent': ('android/ui_shell/phone.blood','app.device.Folder(root.clone())'),
    'Files': ('mac/ui-shell/extensions/fill/fill_ext.blood','app.places.Selected(folder.clone())'),
    'Disks': ('web-demo/blood/web/account.blood',''),
    'Bad': ('checks/walks/walker/world.blood','app.device.Memory(files)'),
}
for name,(path,provider) in adapters.items():
    layer=source(path).split('layer '+name+'(',1)[1].split('\n}',1)[0]
    methods=[]
    for op in ('checked_read','checked_remove'):
        start='    fn '+op+'('
        if start not in layer:
            if not before: raise ValueError('Missing '+name+'.'+op)
            method,=[line for line in source('blood/ui_app/core/device.blood').splitlines() if line.startswith(start+'_name')]
        else:
            method=start+layer.split(start,1)[1].split('\n    fn ',1)[0]
            if 'app.device.Disk.'+op+'(name)' not in method: raise ValueError(method)
            if provider:
                if provider not in method: raise ValueError(method)
                method=method.replace(provider,'app.device.Memory(state)')
        methods.append(method)
    with tempfile.TemporaryDirectory() as tmp:
        d=Path(tmp)
        subprocess.run([sys.executable,here/'test.py',root,d],check=True,stdout=subprocess.DEVNULL)
        p=d/'app/cuts_tests.blood'
        tests=p.read_text().replace('app.device.Memory(state), app.rng.Order','Shell(state), app.rng.Order')
        shim='''layer Shell(state: std.sync.Shared<std.sync.Mutex<app.device.Trace>>): app.device.Disk needs { app.device.Disk } {
    fn names(folder: str) -> Vec<str> { app.device.Disk.names(folder) }
    fn read(name: str) -> Option<Vec<u8>> { app.device.Disk.read(name) }
    fn write(name: str, bytes: [u8]) -> bool { app.device.Disk.write(name,bytes) }
    fn soon(name: str, bytes: [u8]) -> Option<bool> { app.device.Disk.soon(name,bytes) }
    fn settled(folder: str) -> bool { app.device.Disk.settled(folder) }
    fn remove(name: str) { app.device.Disk.remove(name) }
    fn alone(name: str, f: || -> ()) { app.device.Disk.alone(name) { f() } }
'''
        if name=='Bad' and not before:
            methods[1]=methods[1].replace('is_dead(t)', 'false')
        shim+='\n'.join(methods)+'\n}\n'
        tests=tests.replace('provide { Shell(state),','provide { app.device.Memory(state), Shell(state),')
        if before:
            tests=tests.split('test "',1)[0]+'''test "old checked defaults refuse a healthy save" {
    let (r,ok) = save_case(app.device.Trace {}, 0)
    assert !ok && r.writes == 0
}
'''
        p.write_text(tests.replace('namespace app.stored','namespace app.stored\n'+shim))
        proc=subprocess.run(['blood','test','app'],cwd=d,env=dict(os.environ,BLOOD_NO_VERDICT_CACHE='1'),text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
        print(name,proc.stdout.strip(),flush=True)
        proc.check_returncode()
        count=1 if before else 6
        if f'executed={count} passed={count} failed=0' not in proc.stdout: raise ValueError(name)
