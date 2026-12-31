"""Check pinned Swift and Blood files and project paired decisions to pCIC."""
import hashlib, os, re, subprocess, shutil, sys
from pathlib import Path
root, group = Path(sys.argv[1]), sys.argv[2]
here = Path(__file__).resolve().parent
rev = '3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8'
repo = Path(os.environ.get("VULTI_RUST") or sys.exit("Set VULTI_RUST to a clone of github.com/vultisig/vulti that holds 3f6bfc16"))
for package in ('vault','emergency'):
    if not re.search('^vulti-core = .*rev = "'+rev+'"', (root/f'harness-{package}/Cargo.toml').read_text(), re.M):
        raise ValueError(package)
files = {}
for row in (here/'sources.sha256').read_text().splitlines():
    digest, path = row.split()
    raw = (subprocess.check_output(['git','-C',str(repo),'show',rev+':'+path])
           if path.startswith(('crates/', 'apple/')) else (root/path).read_bytes())
    if hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError('Review source before rebuilding: '+path)
    files[Path(path).stem] = raw.decode()
def sequence(file, *steps):
    src = files[file]
    pos = 0
    for line in steps:
        pos = src.index(line,pos)+len(line)

pkg = Path('apps/vproof')
(pkg/'specs').mkdir(parents=True)
shutil.copyfile(here.parent/'vaultlife/package.blood', pkg/'package.blood')
body = ['namespace vproof']
specs = ['namespace vproof']
names = []
def emit(name, args, implementation, post, kind='u64', pre='true'):
    decl = ', '.join(x+': u64' for x in args.split())
    body.append(f'fn {name}({decl}) -> {kind} {{\n    {implementation}\n}}\n')
    specs.append(f'''priv fn pre_{name}({decl}) -> bool {{ {pre} }}
priv fn post_{name}({decl}, ret: {kind}) -> bool {{ {post} }}
@derive(Copy)
@verify.Contract(target: {name}, pre: pre_{name}, post: post_{name}, total: true)
priv struct {name.title().replace('_','')}Spec {{}}
''')
    names.append(name+'.verified')
def pair(name,args,swift,blood,post,bpost=None,relation='ret',pre='true',ref='swift_'):
    emit(ref+name,args,swift,post,pre=pre)
    emit('blood_'+name,args,blood,bpost or post,pre=pre)
    passed=', '.join(args.split())
    emit('same_'+name,args,f'let x = {ref}{name}({passed})\n    let y = blood_{name}({passed})\n    x == y',relation,'bool',pre)

if group=='selection':
    sequence('Storage','func find(name:', 'if var real = try load(slot, name: name)', 'real.decoySlot = decoySlot', 'vault: real)', 'if var decoy = try load(decoySlot, name: name)', 'decoy.isDecoy = true','vault: decoy)', 'vault: nil)')
    # A load of a file that can be read is absent(0), present(1), or a thrown failure(above 1).
    # Swift's load takes a file that cannot be read for none (`try? Data(contentsOf:)`). Since 78cea190
    # Blood refuses it (`slot_file`), for the name's slot only after the companion's was read too:
    # that is the pair refuse_unread below, and find and admit are of files that can be read.
    sequence('Storage','func load(_ slot: VaultSlot, name: String) throws -> StoredVault? {', 'guard let blob = try? Data(contentsOf: url(slot)) else { return nil }')
    sequence('stored','fn sure_read(', 'app.device.Disk.checked_read(name) else { fail unread() }', 'fn slot_file(', 'sure_read(file_of(slot)?)?', 'fn load_with(', 'let .Some(blob) = slot_file(slot)? else { return .None }')
    sequence('stored','fn find(name:', 'let known = true', 'match app.device.Disk.checked_read(file_of(slot)?) {', '.Some(file) => { if file is .Some(blob) { real = .Some(load_from(slot, blob, name, true)?) } }', '.None => { known = false }', 'if move real is .Some(r)', 'v.decoy_slot = decoy_slot','vault: .Some(move v)', 'let other = load(decoy_slot, name)?', 'if move other is .Some(r)', 'if !known { v.end_keeping_slot(); fail unread() }', 'v.decoy = true','app.call.end(slot)','slot: 0, decoy_slot, vault: .Some(move v)','if !known { fail unread() }','vault: .None')
    pair('find','named other',
        '''if named > 1 { return 3 }
    if named == 1 { return 1 }
    if other > 1 { return 3 }
    if other == 1 { return 2 }
    0''',
        '''if named == 1 { return 1 }
    if named != 0 { return 3 }
    if other == 1 { return 2 }
    if other != 0 { return 3 }
    0''',
        'if named == 1 { ret == 1 } else if named > 1 { ret == 3 } else if other == 1 { ret == 2 } else if other > 1 { ret == 3 } else { ret == 0 }')
    sequence('EmergencyModel','private func restoreWith(', 'let (g, found) = try await self.open(', 'guard found.vault == nil else { throw RestoreError.vaultHere }', 'RestoreOnNewDevice.prepare(')
    sequence('renew','pub fn restore(', 'let f = app.stored.find(name)?','if move f.vault is .Some(v)', 'fail app.call.Fault', 'from_backup(')
    pair('admit','named other',
        '''let found = swift_find(named, other)
    if found == 0 { return 1 }
    0''',
        '''let found = blood_find(named, other)
    if found != 0 { return 0 }
    1''',
        'if named == 0 && other == 0 { ret == 1 } else { ret == 0 }')
    # The two pairs above are of files that can be read. This one is of a file that cannot:
    # whether find refuses for that reason alone (1) or not (0). named_done: the name's slot gave
    # a vault or its load threw, so the companion's is not asked. Swift's load takes a file that
    # cannot be read for none and never refuses for it. Blood refuses for the name's file, and
    # for the companion's when it is asked.
    pair('refuse_unread','named_unread named_done other_unread',
        '0',
        '''if named_unread != 0 { return 1 }
    if named_done != 0 { return 0 }
    if other_unread != 0 { return 1 }
    0''',
        'ret == 0',
        'if named_unread != 0 { ret == 1 } else if named_done != 0 { ret == 0 } else if other_unread != 0 { ret == 1 } else { ret == 0 }',
        'if named_unread != 0 { !ret } else if named_done != 0 { ret } else if other_unread != 0 { !ret } else { ret }')
    sequence('AppModel','func enterUnlocked(', 'if !stored.isDecoy, !store.isMain(stored.vault) { try? store.setMain(stored) }')
    sequence('Storage','func isMain(', 'return main.vaultBytes() == mine', 'func setMain(', 'guard !isMain(vault) else { return }', 'main.removeNotes()', 'main.clearSyncFiles()', 'try main.publish(vault)', 'main.keepEmptyLogCopy()')
    sequence('keys','fn enter_shown(', 'o.stored.set_main()?', 'fn enter(', 'o.stored.set_main()?')
    sequence('stored','fn Stored.set_main(', 'if s.decoy { return }', 'let new = sure_read(MAIN)? != .Some(blob.clone())','if new {', 'app.beside.clear()', 'app.places.put_new(MAIN, blob)', 'if new { app.beside.keep_empty_log()? }')
    pair('switch','decoy previous opened',
        '''if decoy == 0 && previous != opened { return opened }
    previous''',
        '''if decoy != 0 { return previous }
    opened''',
        'if decoy != 0 { ret == previous } else { ret == opened }')
    pair('clear','decoy previous opened',
        '''if decoy == 0 && previous != opened { return 1 }
    0''',
        '''if decoy != 0 { return 0 }
    if previous != opened { return 1 }
    0''',
        'if decoy == 0 && previous != opened { ret == 1 } else { ret == 0 }')
    # The two pairs above are of a main vault's file that can be read. This one is of one that
    # cannot: whether what lay beside the main vault is cleared and the file written for that
    # reason (1) or not (0). Swift reads it with `try?` and takes it for another vault's.
    # Blood refuses (3a08cf07): `sure_read`.
    sequence('SharedContainer','func vaultBytes() -> Data? { try? Data(contentsOf: vaultURL) }')
    pair('clear_unread','decoy unread',
        '''if decoy != 0 { return 0 }
    if unread != 0 { return 1 }
    0''',
        '0',
        'if decoy != 0 { ret == 0 } else if unread != 0 { ret == 1 } else { ret == 0 }',
        'ret == 0',
        'if decoy != 0 { ret } else if unread != 0 { !ret } else { ret }')
elif group=='restore':
    sequence('EmergencyKey','enum RestoreOnNewDevice','static func prepare(', 'try restoreUnlock(', 'try r.unlocked.openBackup(', 'try log.apply(', 'try OneDeviceKeys.reshare(', 'try r.unlocked.reconcile(', 'if let d = contents.decoy, let v = try? Vault.fromBytes(bytes: d.vault)', 'decoy = v','decoy = try r.unlocked.createDecoy(', 'log.add(sealed:', 'deviceId: 1,','roster: [1:', 'static func commit(', 'try store.saveSetup(p.stored, decoy: p.decoy)')
    sequence('renew','fn from_backup(', 'v.stored.device = 1', 'v.stored.roster = [(1,', 'vb_mac_restore_unlock(', 'let made = reshare(', 'let held = app.backup.log_of(', 'app.backup.merge(', 'vb_mac_unlocked_vault_reconcile(', 'if c.decoy is .Some(d)', 'v.decoy = try { app.call.made(|mut out| mac.opening.vb_mac_vault_from_bytes(d.vault, mut out))? } catch { app.call.Fault { .. } => 0 }', 'if v.decoy == 0 {','vb_mac_unlocked_vault_create_decoy(', 'app.session.decoy_record(', 'app.session.add(')
    # 1 = create and record, 2 = decode existing record. A record that does not decode counts as
    # none on both sides since the picture-alone change: Blood no longer stops there (it did, code 3).
    pair('prepare','present valid',
        '''if present != 0 && valid != 0 { return 2 }
    1''',
        '''if present != 0 {
        if valid != 0 { return 2 }
    }
    1''',
        'if present != 0 && valid != 0 { ret == 2 } else { ret == 1 }',
        'if present != 0 && valid != 0 { ret == 2 } else { ret == 1 }',
        'ret')
    sequence('Storage','func newDecoy(', 'log: VaultLog()', 'isDecoy: true', 'func saveSetup(', 'try save(v)', 'let d = newDecoy(of: v, vault: decoy)', 'try save(d)')
    sequence('keys','fn Alone.commit(', 'let d = app.stored.decoy_of(a.stored, a.decoy)?', 'a.stored.saved_with(.Some(d.sealed()?))?', 'a.stored.set_main()?')
    sequence('stored','fn decoy_of(', 'let held = held_decoy(real)?','if move held is .Some(h)', 'if blob_of_vault(d.vault)? == blob_of_vault(v)?','d.decoy = true','return d','let d = Stored.empty()', 'd.slot = real.decoy_slot','vb_mac_vault_log_new(', 'd.decoy = true')
    # Prepared restores began with no slot. A later insertion is a distinct input.
    pair('reuse','held equal',
        '0',
        '''if held != 0 {
        if equal != 0 { return 1 }
    }
    0''',
        'ret == 0','if held != 0 && equal != 0 { ret == 1 } else { ret == 0 }',
        'if held != 0 && equal != 0 { !ret } else { ret }')
    sequence('EmergencyModel','func commitRestore(', 'try RestoreOnNewDevice.commit(', 'self.adoptFirstVault(p.stored)', 'try await self.enterUnlocked(')
    sequence('AppModel','func adoptFirstVault(', 'if !store.hasMain { try? store.setMain(v) }','func enterUnlocked(', 'if !stored.isDecoy, !store.isMain(stored.vault) { try? store.setMain(stored) }')
    pair('publish','previous restored',
        '''let first = if previous == 0 { restored } else { previous }
    if first != restored { return restored }
    first''',
        'restored','ret == restored')
    sequence('Storage','func loadDecoy(', 'var d = try load(slot, name: real.name)', 'try d.vault.toBytes() == vault else { return nil }', 'd.isDecoy = true', 'return d')
    sequence('VaultOps','let existing = try? store.loadDecoy(', 'let decoy = existing ?? store.newDecoy(')
    pair('mirror_reuse','held equal',
        '''if held == 0 { return 0 }
    if equal == 0 { return 0 }
    1''',
        '''if held != 0 {
        if equal != 0 { return 1 }
    }
    0''',
        'if held != 0 && equal != 0 { ret == 1 } else { ret == 0 }')
elif group=='mirror':
    sequence('VaultOps','static func keep(', 'if stored.isDecoy {', 'guard contents.decoy == nil else { return nil }', 'return try decoyEntry(state: DecoyState(vault: Data()', 'guard stored.decoySlot != nil else { return nil }', 'guard let state = contents.decoy else {','return try decoyEntry(', 'let existing = try? store.loadDecoy(')
    sequence('session','fn Open.keep_decoy(', 'if o.stored.decoy {', 'if o.contents.decoy.is_none() { o.save(decoy_record([], now)?, now)? }','return','let m = o.mirrored(now)?', 'fn Open.mirrored(', 'if o.stored.decoy || o.stored.decoy_slot == 0 { return .None }','let .Some(state) = o.contents.decoy else { return .None }', 'vb_mac_unlocked_vault_open_decoy(')
    pair('keep','decoy slot state',
        '''if decoy != 0 {
        if state != 0 { return 0 }
        return 1
    }
    if slot == 0 { return 0 }
    if state == 0 { return 2 }
    3''',
        '''if decoy != 0 {
        if state == 0 { return 1 }
        return 0
    }
    if slot == 0 { return 0 }
    if state == 0 { return 0 }
    3''',
        'if decoy != 0 { if state == 0 { ret == 1 } else { ret == 0 } } else if slot == 0 { ret == 0 } else if state == 0 { ret == 2 } else { ret == 3 }',
        'if decoy != 0 { if state == 0 { ret == 1 } else { ret == 0 } } else if slot == 0 { ret == 0 } else if state == 0 { ret == 0 } else { ret == 3 }',
        'if decoy == 0 && slot != 0 && state == 0 { !ret } else { ret }')
    sequence('VaultOps','static func toggled(', 'guard var state = contents.decoy else { return nil }', 'state.ids.removeAll { $0 == id }', 'if on { state.ids.append(id) }', 'static func retiredSet(', 'guard var state = contents.decoy, state.retired != on else { return nil }', 'state.retired = on','state.updatedAt = max(VaultOps.now(), state.updatedAt + 1)')
    sequence('session','fn Open.decoy_toggled(', 'let .Some(d) = o.contents.decoy else { return .None }','ids.retain { x => x != id }','if on { ids.push(id.clone()) }','fn Open.decoy_retired(', 'let .Some(d) = o.contents.decoy else { return .None }', 'if d.retired == on { return .None }','std.num.max(now, d.updated_at + 1), retired: on')
    pair('toggle','state requested',
        '''if state == 0 { return 0 }
    if requested != 0 { return 2 }
    1''',
        '''if state == 0 { return 0 }
    if requested == 0 { return 1 }
    2''',
        'if state == 0 { ret == 0 } else if requested == 0 { ret == 1 } else { ret == 2 }')
    pair('stamp','prior now',
        '''let next = prior + 1
    if next > now { return next }
    now''',
        '''let next = prior + 1
    if now >= next { return now }
    next''',
        'ret > prior && (if now > prior { ret == now } else { ret == prior + 1 })',pre='prior < 18446744073709551615')
    sequence('VaultOps','static func shows(', '!$0.deleted && $0.file == nil && (ids.contains($0.id) || (state.retired && $0.retiredAt != 0))', 'c.retiredAt = 0')
    sequence('session','fn Open.mirrored(', 'if state.shown.contains(e.id) && !e.deleted && e.file.is_none()', 'if !state.shown.contains(e.id) || e.deleted || e.file.is_some() { continue }', 'x.retired_at = 0','mac.wire.put_entry(mut b, x)')
    pair('show','selected deleted file',
        '''if deleted == 0 && file == 0 && selected != 0 { return 1 }
    0''',
        '''if selected == 0 || deleted != 0 || file != 0 { return 0 }
    1''',
        'if deleted == 0 && file == 0 && selected != 0 { ret == 1 } else { ret == 0 }')
elif group=='predicates':
    # Substitute only bound atoms, preserving logical connectives and grouping.
    def expr(file,start,end,atoms):
        src=files[file]
        if src.count(start)!=1: raise ValueError(start)
        frag=src.split(start,1)[1].split(end,1)[0]
        for atom,replacement in atoms:
            if frag.count(atom)!=1: raise ValueError((frag,atom))
            frag=frag.replace(atom,'('+replacement+')')
        return ' '.join(frag.split())
    def branch(condition,skip=False):
        return ('if '+condition+' { return 0 }\n    1' if skip else
                'if '+condition+' { return 1 }\n    0')
    rust=expr('lib','have.retain(|e| {','});',[
        ('e.id != DECOY_ENTRY_ID','decoy == 0'),
        ('e.id != SHARED_ENTRY_ID','shared == 0'),
        ('status_device(&e.id).is_none()','status == 0'),
        ('activity::record_device(&e.id).is_none()','activity == 0')])
    port=expr('reconcile','let id = held[i].id\n        if ',' { continue }',[
        ('id == DECOY_ENTRY_ID','decoy != 0'),
        ('id == mac.sharing.SHARED_ENTRY_ID','shared != 0'),
        ('mac.sharing.status_device(id).is_some()','status != 0'),
        ('actlog.activity.is_record(id)','activity != 0')])
    pair('retain','decoy shared status activity',branch(rust),branch(port,True),
         'if decoy == 0 && shared == 0 && status == 0 && activity == 0 { ret == 1 } else { ret == 0 }',ref='rust_')
    rust=expr('lib','let had = behind::synced_at(e.updated_at, &e.notes);','}) {',[
        ('behind::ahead(had, now)','ahead != 0'),
        ('e.username != w.username','renamed != 0')])
    port=expr('reconcile','let new = behind.synced_at(w.updated_at, behind.seen_note(w.notes))\n            if ',' { continue }',[
        ('behind.ahead(had, now)','ahead != 0'),
        ('held[i].username != w.username','renamed != 0')]).replace('new','at')
    pair('device','had at ahead renamed',branch(rust),branch(port,True),
         'if had < at || (had != at && ahead != 0) || renamed != 0 { ret == 1 } else { ret == 0 }',ref='rust_')
    rust=expr('lib','.filter(|w| !w.deleted && w.file.is_none() && ',')\n            {',[
        ('device_of(&w.id).is_none()','device == 0')])
    port=expr('reconcile','for w in wanted {\n        if !copied(w) || ',' { continue }',[
        ('device_of(w.id).is_some()','device != 0')])
    sequence('reconcile','fn copied(w: vault.entry.Entry) -> bool { !w.deleted && w.file.is_none() }')
    pair('copy','deleted file device',branch('deleted == 0 && file == 0 && '+rust),
        branch('!(deleted == 0 && file == 0) || '+port,True),
        'if deleted == 0 && file == 0 && device == 0 { ret == 1 } else { ret == 0 }',ref='rust_')
    sequence('lib','.filter(|e| device_of(&e.id).is_none())','.any(|w| w.id == e.id && !w.deleted && w.file.is_none())','deleted: true,')
    sequence('reconcile','if copied(w) { copies.insert(w.id.clone(), true) }', 'if device_of(e.id).is_some() || copies.contains_str(e.id) { continue }','deleted: true,')
    pair('tombstone','device wanted',
        branch('device == 0 && wanted == 0'),branch('device != 0 || wanted != 0',True),
        'if device == 0 && wanted == 0 { ret == 1 } else { ret == 0 }',ref='rust_')
else:
    raise ValueError(group)
(pkg/'body.blood').write_text('\n'.join(body))
(pkg/'specs/decoy_spec.blood').write_text('\n'.join(specs))
Path('decoy_'+group+'.names').write_text('\n'.join(names)+'\n')
