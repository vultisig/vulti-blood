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
("a new quick key over a vault","core/device_keys.blood","vault_here && !(said is .Unavailable { .. }) && gone(shared)","false","device_keys_tests"),
("a store that could not be told is none","core/device_keys.blood","    if app.device.Disk.read(app.places.UNREAD).is_some() { return true }\n","    if app.device.Disk.read(app.places.UNREAD).is_some() { return false }\n","device_keys_tests"),
("a store under another name not looked for","own_keys.blood","if !folders.is_empty() { return","if false { return","own_keys_tests"),
("an update without files and keys is a new device","own_keys.blood","(app.device.Disk.updated() || ","(false || ","own_keys_tests"),
("the page that stops is not drawn","screens/entry.blood","if s.own.stop != .No { draw_stopped(s, mut v, c); if s.sheet == .AskAnew { draw_asked_now(s, mut v, c) }; return }","","own_keys_tests"),
("what waits goes on under the page","own_keys.blood","    if stop != .No { s.own.stop","    if stop != .No { s.own.wait = false; s.own.stop","own_keys_tests"),
("anew without the word","state.blood",'        .AskAnew => s.fields[WORD].value == "START"\n',"        .AskAnew => true\n","own_keys_tests"),
("anew without moving the old files","own_keys.blood","app.device_keys.vault_here() && app.device.Disk.set_aside(aside).is_none()","false","own_keys_tests"),
("the mark not asked for","own_keys.blood"," || app.device.Disk.read(app.places.HAD).is_some()","","own_keys_tests"),
("the mark stays after Start anew","own_keys.blood","    if !aside.is_empty() { app.device.Disk.remove(app.places.HAD) }\n","","own_keys_tests"),
("no mark with the first save","core/stored.blood","    app.places.mark_had()\n","","device_keys_tests"),
("each save writes the mark","core/places.blood","if app.device.Disk.read(HAD).is_none() {","if true {","device_keys_tests"),
("the mark stays after Delete vault","core/stored.blood","; app.device.Disk.remove(app.places.HAD)","","device_keys_tests"),
("a code's name not looked up in the other vault","flow.blood","if sought != .Named && ","if false && ","places_tests"),
("the rosters not asked first","flow.blood","if s.may_cross(o.purpose) && !app","if false && !app","places_tests"),
("a decoy taken for the vault of that name","flow.blood","{ if !v.decoy {","{ if true {","places_tests"),
("the roster goes before the name","flow.blood","if mine != theirs { theirs } else","if known != knows { knows } else","places_tests"),
("a code that could not cross stays","vaults.blood","{ s.picker.code.wipe(); s.error","{ s.error","places_tests"),
("another app's folder taken for ours","core/build_kind.blood",'["Vulti Blood", "Vulti Blood Screens"','["Another app", "Vulti Blood", "Vulti Blood Screens"',"places_tests"),
("what is no vault's goes too","core/places.blood",'const ALL: [str; 19] = ["had-vault", ','const ALL: [str; 20] = ["help.json", "had-vault", ',"places_tests"),
("Delete vault says nothing of names left","work.blood","            if named { fail app.stored.unwritten() }\n","","delete_full"),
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
