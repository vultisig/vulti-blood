import subprocess,shutil,re,os
"""Broken copies of the app's core: each must turn a test red. broken.py <folder made by run.sh>"""
import sys; from concurrent.futures import ThreadPoolExecutor; W=sys.argv[1]+'/new/app'; B=sys.argv[1]+'/b'
C=[
("the decoy gets no box",'core/stored.blood','    d.put_other(ALONE, other_field(real.others, ALONE))\n',''),
("the slot's box is not read",'core/stored.blood','"backup", "alone", "prev"]','"backup", "prev"]'),
("a key change keeps the old box",'core/keychange.blood','    s.put_other(ALONE, .None)\n',''),
("the decoy's box is not made anew",'core/keychange.blood','        d.boxed_anew(boxed, now)\n',''),
("the old backup still counts after a new key",'core/alone_key.blood','    s.keep_box(four, now)\n    s.forget_backup()\n','    s.keep_box(four, now)\n'),
("a backup without the boxes",'core/backup.blood','let boxes = o.stored.boxes()?','let boxes: Vec<u8> = []'),
("a box that does not read is left out in silence",'core/alone_key.blood','if s.boxes_lost || other_field(s.others, ALONE).is_some() { fail','if s.boxes_lost { fail'),
("the old picture seals the new share 4",'core/renew.blood','vb_mac_hidden_picture_seal(m.picture, m.code','vb_mac_hidden_picture_seal(m.picture, spare'),
("share 5 twice in a new vault",'core/keys.blood','vb_mac_hidden_picture_seal(a.picture, a.code','vb_mac_hidden_picture_seal(a.picture, spare'),
("a decoy's backup is refused",'core/renew.blood','catch { app.call.Fault { .. } => 0 } }\n    if v.decoy','catch { e => fail e } }\n    if v.decoy'),
("the notice is gone",'core/alone_key.blood','    s.boxes_lost = s.boxes_lost ||','    let _ = s.boxes_lost ||'),
("the notice is found and not heeded",'core/alone_key.blood','if s.boxes_lost || other_field','if other_field'),
("the file is never written",'core/alone_key.blood','let _ = app.places.put(PICTURE_ONLY, m)','let _ = m'),
("the vault does not take the box from its decoy",'core/alone_key.blood','        s.put_box(Boxed { four: i.four.clone(), seen: i.seen })\n        s.save()?\n',''),
("the vault does not give the box to its decoy",'core/alone_key.blood','        if !same { d.put_box(Boxed { four: m.four.clone(), seen: m.seen }) }\n',''),
("a decoy owes a backup only after its own new key",'core/alone_key.blood','s.picture_only() && app.backup.kept(s).mark.is_none() }','s.picture_only() && app.backup.kept(s).mark.is_none() && (!s.decoy || (if s.boxed() is .Some(b) { b.own != 0 } else { false })) }'),
("the vault's first mark is its own alone",'core/alone_key.blood','if !s.decoy && s.decoy_slot != 0 && s.picture_only() {','if false {'),
("the decoy's mark follows every backup of the vault",'core/alone_key.blood','            if app.backup.kept(d).mark.is_none() {','            if true {'),
("a refused decoy takes the vault's mark with it",'core/alone_key.blood','                if both { return }\n','                if both { return } else { fail unwritten() }\n'),
("a mark that the decoy missed is not given later",'core/alone_key.blood','let unmarked = mark.is_some() && app.backup.kept(d).mark.is_none()','let unmarked = false'),
("the decoy's mark says that it held something",'core/alone_key.blood','                d.put_mark(app.backup.Mark { at: mark.at, newest: 0, count: 0 })','                d.put_mark(app.backup.Mark { at: mark.at, newest: 1766700001, count: 1 })'),
("the decoy's own box is taken for the vault's",'core/alone_key.blood','        if i.own != 0 { return }\n',''),
("a decoy's new key makes the vault's code a loss",'core/alone_key.blood','b.own == 1 } else','b.own == 9 } else'),
("a loss is forgotten after the decoy's new key",'core/alone_key.blood','{ 2 } else { 1 }','{ 1 } else { 1 }'),
("a decoy says that its picture opens nothing",'core/backup.blood','opens || o.stored.decoy','opens'),
("a vault with a code is said to have none",'core/alone_key.blood','{ s.one_device() && s.boxed().is_some()','{ s.one_device()'),
("asked for the picture at once",'core/alone_key.blood','now - b.seen >= ASK_AFTER','now >= b.seen'),
("the answer is forgotten",'core/alone_key.blood','seen: now, own: b.own }) } }','seen: b.seen, own: b.own }) } }'),
("any backup is said to open",'core/backup.blood','    } catch { app.call.Fault { .. } => false }\n}\n\n/// The same, asked of','    } catch { app.call.Fault { .. } => true }\n}\n\n/// The same, asked of'),
("a backup is owed for ever",'core/alone_key.blood','&& app.backup.kept(s).mark.is_none() }','}'),
]
for name,f,a,b in C:
    n=open(f'{W}/{f}').read().count(a); assert n==1,(name,n)
def one(c):
    i,(name,f,a,b)=c; at=f'{B}{i}'
    shutil.rmtree(at,ignore_errors=True); shutil.copytree(W,at)
    t=open(f'{at}/{f}').read(); open(f'{at}/{f}','w').write(t.replace(a,b))
    r=subprocess.run(['blood','test'],cwd=at,capture_output=True,text=True); o=r.stdout+r.stderr
    shutil.rmtree(at)
    m=re.search(r'listed=.*',o); s=m[0] if m else o[-300:]
    ok='failed=0' not in s and 'refused=0' in s and 'blood trap' in o and 'timed out' not in o
    print('caught ' if ok else 'MISSED ',name,'|',s,flush=True); return ok
# Unbroken copies under the same load must be green, or red says nothing.
def sound(i):
    at=f'{B}s{i}'; shutil.rmtree(at,ignore_errors=True); shutil.copytree(W,at)
    r=subprocess.run(['blood','test'],cwd=at,capture_output=True,text=True); shutil.rmtree(at); o=r.stdout+r.stderr
    if r.returncode: print(o[-3000:])
    return r.returncode==0
with ThreadPoolExecutor(3) as p:
    if not all(p.map(sound,range(3))): sys.exit('an unbroken copy is red')
print('3 unbroken copies green',flush=True)
with ThreadPoolExecutor(3) as p: good=sum(p.map(one,enumerate(C)))
print(good,'of',len(C)); sys.exit(good!=len(C))
