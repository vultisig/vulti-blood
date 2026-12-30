import subprocess,shutil,re,os
"""Broken copies of the app's core: each must turn a test red. broken.py <folder made by run.sh>"""
import sys; W=sys.argv[1]+'/new/app'; B=sys.argv[1]+'/b'
C=[
("the decoy gets no box",'core/stored.blood','    d.put_other(ALONE, other_field(real.others, ALONE))\n',''),
("the slot's box is not read",'core/stored.blood','"backup", "alone", "prev"]','"backup", "prev"]'),
("a key change keeps the old box",'core/keychange.blood','    s.put_other(ALONE, .None)\n',''),
("the decoy's box is not made anew",'core/keychange.blood','        d.boxed_anew(boxed, now)\n',''),
("the old backup still counts after a new key",'core/alone_key.blood','    s.forget_backup()\n',''),
("a backup without the boxes",'core/backup.blood','let boxes = o.stored.boxes()?','let boxes: Vec<u8> = []'),
("a box that does not read is left out in silence",'core/alone_key.blood','        if other_field(s.others, ALONE).is_some() { fail bad() }\n',''),
("the old picture seals the new share 4",'core/renew.blood','vb_mac_hidden_picture_seal(m.picture, m.code','vb_mac_hidden_picture_seal(m.picture, spare'),
("share 5 twice in a new vault",'core/keys.blood','vb_mac_hidden_picture_seal(a.picture, a.code','vb_mac_hidden_picture_seal(a.picture, spare'),
("a decoy's backup is refused",'core/renew.blood','catch { app.call.Fault { .. } => 0 } }\n    if v.decoy','catch { e => fail e } }\n    if v.decoy'),
("the locked device is not told",'core/beside.blood','if s.picture_only() { m.set_num(PICTURE_ONLY, 1) }',''),
("a vault with a code is said to have none",'core/alone_key.blood','s.one_device() && s.boxed().is_some()','s.one_device()'),
("asked for the picture at once",'core/alone_key.blood','now - b.seen >= ASK_AFTER','now >= b.seen'),
("the answer is forgotten",'core/alone_key.blood','{ s.keep_box(b.four, now) }','{ s.keep_box(b.four, b.seen) }'),
("any backup is said to open",'core/backup.blood','    } catch { app.call.Fault { .. } => false }\n}\n\n/// What a restore did','    } catch { app.call.Fault { .. } => true }\n}\n\n/// What a restore did'),
("a backup is owed for ever",'core/alone_key.blood','&& app.backup.kept(s).mark.is_none()',''),
]
bad=0
for name,f,a,b in C:
    shutil.rmtree(B,ignore_errors=True); shutil.copytree(W,B)
    t=open(f'{B}/{f}').read(); assert t.count(a)==1,(name,t.count(a)); open(f'{B}/{f}','w').write(t.replace(a,b))
    r=subprocess.run(['blood','test'],cwd=B,capture_output=True,text=True); o=r.stdout+r.stderr
    m=re.search(r'listed=.*',o); s=m[0] if m else o[-300:]
    ok='failed=0' not in s and 'refused=0' in s and 'timeout' not in o
    bad+=not ok; print('caught ' if ok else 'MISSED ',name,'|',s,flush=True)
print(len(C)-bad,'of',len(C)); sys.exit(bad!=0)
