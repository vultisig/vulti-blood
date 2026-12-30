"""broken_app.py <workspace made by blood/ui_app/workspace.sh> <new folder>: a mistake put into a copy of the app, one at a time; the tests named with it must see it."""
import subprocess, shutil, pathlib, sys

W, B = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2])
shutil.copytree(W, B, symlinks=True)
L=[("no files the released way","flow.blood","s.file_turn()?; s.files_as_released()? }","s.file_turn()? }","two_tests"),
("files not in the vault given too","flow.blood","own && s.open.contents.blobs.contains(id)","own","two_tests"),
("hello and finish without sketch","core/link.blood",'c.sketches = m.has("sketch")','c.sketches = false && m.has("sketch")',"two_tests"),
("a sketch passed over","core/link.blood",'"summary", "sketch", "fp"','"summary", "fp", "fp"',"two_tests"),
("no fingerprint after an answer","flow.blood","    if n > 0 { s.flow.sketches.moved = s.now }\n    s.tell_fingerprint()?\n","    s.flow.sketches.told = s.my_fingerprint()?\n","two_tests"),
("the second sketch again and again","flow.blood","    if s.flow.sketches.sent_for == both { return }\n","","two_tests"),
("no second sketch","flow.blood","    s.flow.sketches.sent_for = move both\n    s.send_summary()?\n","","two_tests"),
("the count not said","flow.blood",'        if i == 0 { d.num("n", n) }\n','',"two_tests"),
("the old copy stays after an opening","core/session.blood","    app.device.Disk.moved()\n","","places_tests"),
("the old copy stays after Delete vault","core/stored.blood","        app.device.Disk.moved()\n","","places_tests"),
("the old copy goes without the note","core/places.blood",' || !regular("$group/$MOVED")','',"places_tests"),
("the app's own member files go too","core/places.blood",'!(n.name == "blobs" && path.ends_with("/member"))','true',"places_tests"),
("a home half removed is taken","core/places.blood","going(group, n) || going(own, n)","false","places_tests"),
("the flat second vault forgotten","core/places.blood",'preferred.is_empty() && text("$group/$ACTIVE") == "1"','false',"places_tests"),
("released: the waiting saves' names","core/released.blood",'"$n.bin"','n.clone()',"released_tests"),
("released: a cut move not seen","core/released.blood","if app.places.unmoved(root, true, PER_HOME.to_vec()) { return .None }","","released_tests"),
]
seen=0
for name,f,a,b,k in L:
    p=B/"app"/f; src=(W/"app"/f).read_text()
    if a not in src: print("NOT THERE",name); continue
    p.write_text(src.replace(a,b))
    r=subprocess.run(["blood","test","app","-k",k,"--timeout","200"],cwd=B,capture_output=True,text=True)
    p.write_text(src)
    t=([l for l in (r.stdout+r.stderr).splitlines() if "listed=" in l] or ["nothing"])[-1]; ok="failed=0" not in t and "failed=" in t and "refused=0" in t; seen+=ok
    print("seen    " if ok else "NOT SEEN",name,"|",t,flush=True)
print(seen,"of",len(L))
sys.exit(seen!=len(L))
