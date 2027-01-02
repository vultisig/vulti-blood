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
           if path.startswith('apple/') else (root/path).read_bytes())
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

def expression(file,start,end,replace):
    s=files[file]
    if s.count(start)!=1: raise ValueError(start)
    x=s.split(start,1)[1].split(end,1)[0]
    for atom,value in replace:
        if x.count(atom)!=1: raise ValueError(atom)
        x=x.replace(atom,value)
    return x

sequence('Storage','private let io = NSLock()', 'func save(_ v: StoredVault)', 'try io.withLock {','let newer = newerInSlot(than: v)', 'if let newer {','v.share = newer.share','v.roster = newer.roster','"log": Wire.b64(try v.log.toBytes())','try sealed.write(to: url(v.slot), options: .atomic)','levelLocked()', 'private func newerInSlot(', 'guard let blob = try? Data(contentsOf: url(v.slot))', 'let share = try? KeyShare.fromBytes(', 'share.epoch() > v.share.epoch(), share.vaultPublicKey() == v.vaultPublicKey,','let roster = try? Wire.parseIdMap(', 'else { return nil }','return (share, roster, j)')
sequence('stored','fn newer_in_slot(', 'app.device.Disk.checked_read(file_of(s.slot)?) else { fail unwritten() }','let .Some(blob) = move found else { return .None }','if std.bytes.eq(d.mark, mark_of(blob)) { return .None }','let there = try { load_from(s.slot, blob, s.name, false)? } catch { e => if s.anew && is_damaged(s.slot, blob) { return .None } else { fail e } }','let same = blob_of_vault(there.vault)? == blob_of_vault(s.vault)?','if same && there.epoch()? > s.epoch()? { return .Some(move there) }','if !same && !s.decoy { fail app.call.Fault { tag: app.call.OTHER, why: TAKEN } }','fn Stored.saved_with(', 'let done: Result<(), app.call.Fault> = .Err(unwritten())', 'app.device.Disk.alone(WRITING) { done = try { all.push(s.sealed()?); write_held(all)? } }', 'if done is .Err(e) { fail e.clone() }','fn Stored.sealed(', 'if move newer_in_slot(s)? is .Some(n)','let bytes = at.sealed_in(s, s.slot, log)?', 'let bytes = s.sealed_in(s, s.slot, log)?','fn Stored.sealed_in(', 'vb_mac_key_share_to_bytes(keys.share,','let vault = blob_of_vault(s.vault)?','for i in 0..keys.roster.len()')
swift=expression('Storage','let share = try? KeyShare.fromBytes(bytes: try j.bytes("share")),\n              ', ',\n              let roster =',[
    ('v.share.epoch()', 'proposed'),('share.epoch()', 'disk'),(', share.vaultPublicKey() == v.vaultPublicKey',' && same != 0')])
blood=expression('stored','if same && there.epoch()? > ', ' { return .Some(move there) }',[('s.epoch()?','proposed')])
blood='same != 0 && disk > '+blood
if group=='history':
    for prefix,cond in [('swift_',swift),('blood_',blood)]:
        emit(prefix+'prefer','disk proposed same',f'if {cond} {{ return 1 }}\n    0',
            'if disk > proposed && same != 0 { ret == 1 } else { ret == 0 }')
    # Successful lock, existing readable same-vault slot, no marked fast path.
    # Surviving whole replacement or no visible change.
    pair('epoch','disk proposed installed',
        '''let newer = swift_prefer(disk, proposed, 1)
    let share = if newer == 1 { disk } else { proposed }
    if installed == 0 { return disk }
    share''',
        '''if installed == 0 { return disk }
    if blood_prefer(disk, proposed, 1) != 0 { return disk }
    proposed''',
        'if installed == 0 || disk > proposed { ret == disk } else { ret == proposed }')
    (pkg/'proofs').mkdir()
    shutil.copyfile(here/'history.proof',pkg/'proofs/history.proof')
    names.append('same_epoch.history')
elif group=='faults':
    sequence('device','pub fn with_slots(', 'if root.is_empty() || !stands(root) { return }', 'if (try std.sys.Fs.make_dir_all(root)) is .Err(_) { return }','"$root/slots.lock"', 'else { return }', 'let held = (try std.sys.Fs.lock(fd, .Exclusive)) is .Ok(_)', 'if held { f() }','std.sys.Fs.close_quiet(move fd)', 'fn checked_read(', 'if kind is std.sys.IoKind.NotFound && stands(root) { .Some(.None) } else { .None }','if name == "slots" { with_slots(root, f); return }')
    sequence('places','if name == "slots" { app.device.with_slots(own, f); return }')
    sequence('patient','let held = ask(d, l, .Alone { name: name.clone() }) is .Held','if may_run(name == "slots", held) { f() }', 'if held { let _ = d.calls.try_send((0, .Free)) }')
    sequence('stored','const WRITING: str = "slots"')
    # The worker predicate is verbatim, checked on all four input combinations.
    worker, = [x for x in files['patient'].splitlines() if x.startswith('fn may_run(')]
    body.append(worker)
    specs.append('''priv fn post_may_run(slot: bool, held: bool, ret: bool) -> bool { if slot { ret == held } else { ret } }
@derive(Copy)
@verify.Contract(target: may_run, post: post_may_run, total: true)
priv struct WorkerSpec {}
''')
    names.append('may_run.verified')
    # prepared: the root is named, stands (cf290c91) and can be made.
    # Swift's withLock has no failed callback result. Compare callback admission
    # after it has acquired io to Blood's fallible file-lock prerequisites.
    pair('callback','prepared opened held',
        '1',
        '''if prepared == 0 { return 0 }
    if opened == 0 { return 0 }
    if held == 0 { return 0 }
    1''','ret == 1',
        'if prepared == 0 { ret == 0 } else if opened == 0 { ret == 0 } else if held == 0 { ret == 0 } else { ret == 1 }',
        'if prepared == 0 { !ret } else if opened == 0 { !ret } else if held == 0 { !ret } else { ret }')
    # read: absent(0), loaded(1), damaged: its seal does not open it(2), any other failure(3 and more:
    # the disk gave no answer, or the seal opens it and it does not load). anew: the saver is a decoy
    # just made in the place of one that is not there or is damaged (b3ae493f), and nothing else is.
    # Candidate source is local(1), disk(2), or aborted(0). Blood takes local over a failed read only
    # for a damaged slot and a decoy made anew; Swift for every failed read.
    # taken: the slot loads, holds another vault, and the saver is no decoy. Since 78cea190 Blood
    # refuses then; Swift takes local. The later share of the same vault is asked first, as in the source.
    # After the two failures, `read != 1` is an absent slot.
    sequence('stored','fn is_damaged(', 'if blob.len() < 40 { return true }', 'catch { e => e.tag == app.call.OTHER && e.why == "decryption failed" }', 'fn decoy_of(', 'd.anew = true')
    if files['stored'].count('anew = true') != 1: raise ValueError('anew is set in one place')
    pair('candidate','read later anew taken',
        '''if read != 1 { return 1 }
    if later != 0 { return 2 }
    1''',
        '''if read > 2 { return 0 }
    if read == 2 {
        if anew != 0 { return 1 }
        return 0
    }
    if read != 1 { return 1 }
    if later != 0 { return 2 }
    if taken != 0 { return 0 }
    1''',
        'if read == 1 && later != 0 { ret == 2 } else { ret == 1 }',
        'if read > 2 { ret == 0 } else if read == 2 { if anew != 0 { ret == 1 } else { ret == 0 } } else if read != 1 { ret == 1 } else if later != 0 { ret == 2 } else if taken != 0 { ret == 0 } else { ret == 1 }',
        'if read > 2 { !ret } else if read == 2 { if anew == 0 { !ret } else { ret } } else if read != 1 { ret } else if later != 0 { ret } else if taken != 0 { !ret } else { ret }')
    pair('identity','newer public_equal bytes_equal',
        '''if newer != 0 && public_equal != 0 { return 1 }
    0''',
        '''if newer != 0 && bytes_equal != 0 { return 1 }
    0''',
        'if newer == 0 { ret == 0 } else if public_equal == 0 { ret == 0 } else { ret == 1 }',
        'if newer == 0 { ret == 0 } else if bytes_equal == 0 { ret == 0 } else { ret == 1 }',
        'if newer == 0 { ret } else if public_equal == 0 { if bytes_equal == 0 { ret } else { !ret } } else if bytes_equal == 0 { !ret } else { ret }')
    sequence('stored','fn round(', 'if !app.device.again(f, body(n.bytes)) { good = false }', 'if !app.device.Disk.settled("slots") { good = false }','fn write_held(', 'if !round(new) { fail unwritten() }')
    pair('acknowledge','written settled',
        '''if written == 0 { return 0 }
    1''',
        '''if written == 0 { return 0 }
    if settled == 0 { return 0 }
    1''',
        'if written == 0 { ret == 0 } else { ret == 1 }',
        'if written == 0 { ret == 0 } else if settled == 0 { ret == 0 } else { ret == 1 }',
        'if written != 0 && settled == 0 { !ret } else { ret }')
    sequence('VaultOps','static func keep(', 'if changed || decoyChanged || existing == nil { try store.save(decoy) }')
    # A save is two halves: ready seals the companion and writes no slot, write makes the one round.
    # keep does both; the app's save job shows the contents between them (saves.blood).
    sequence('session','fn Open.keep(', 'let r = o.ready(now)', 'o.write(move r, now)?', 'fn Open.ready(', 'ready = o.mirrored(now)?', 'o.made_ready(', 'fn Open.made_ready(', 'decoy: move decoy', 'fn Open.write(', 'let _ = o.told(mut x.decoy)', 'try { o.round(std.mem.replace(mut x.decoy.new, .None), x, now)? } catch { e => { o.untold(); fail e } }', 'if x.failed is .Some(e) { fail e.clone() }', 'fn Open.round(', 'app.beside.note_seen(', 'o.stored.saved_with(move decoy)?', 'o.stored.on_disk = .None', 'fail e', 'o.stored.on_disk = std.mem.replace(mut own.on_disk, .None)', 'app.blobs.remove(g)', 'fn Open.keep_decoy(', 'let m = o.mirrored(now)?', 'app.stored.write_all([move d])?', 'fn Open.mirrored(', 'if changed { .Some(d.sealed()?) } else { .None }')
    sequence('stored','fn Stored.saved_with(', 'if move decoy is .Some(d) { all.push(move d) }','app.device.Disk.alone(WRITING)', 'write_held(all)?','pub fn write_all(', 'app.device.Disk.alone(WRITING) { done = try write_held(new) }')
    # The companion object and prepared bytes are at the same epoch before
    # a second writer changes the slot between projection and installation.
    pair('interleaving','sealed_epoch current',
        'if current > sealed_epoch { return current }\n    sealed_epoch',
        'sealed_epoch',
        'if current > sealed_epoch { ret == current } else { ret == sealed_epoch }',
        'ret == sealed_epoch',
        'if current > sealed_epoch { !ret } else { ret }')
elif group=='authority':
    sequence('Storage','func reshared(', 'guard !v.isDecoy else { return }', 'let waiting = pending.subtracting([v.deviceId])', 'waiting.isEmpty || share.epoch() <= v.share.epoch() ? nil : PrevShare.Kept(', 'real.prev.kept = kept', 'try save(real)', 'if let slot = v.decoySlot, var decoy = try? load(slot, name: v.name)', 'decoy.prev.kept = kept', 'try save(decoy)')
    sequence('keychange','fn Stored.new_keys(', 'if s.decoy { app.call.end(share); return }','if id != s.device { waiting.push(id) }','if share_epoch(share)? <= s.epoch()? { waiting = [] }','let held = held_decoy(s)?', 's.change(share, roster, before, waiting)', 'try s.save()','d.change(copy_share(share)?, roster, before, waiting)','d.save()?','fn Stored.change(', 's.put_prev(before, waiting)')
    sequence('keychange','fn Stored.put_prev(', 'if pending.is_empty() { s.put_other("prev", .None); return }')
    pair('keep_previous','decoy waiting before after',
        '''if decoy != 0 { return 0 }
    if waiting == 0 || after <= before { return 0 }
    1''',
        '''if decoy != 0 { return 0 }
    if after <= before { return 0 }
    if waiting == 0 { return 0 }
    1''',
        'if decoy == 0 && waiting != 0 && after > before { ret == 1 } else { ret == 0 }')
    # companion_fault: the companion's load did not throw(0), it is damaged: its seal does not open it(1),
    # it threw otherwise(2 and more). Since b3ae493f a damaged companion is as none on the Blood side.
    # Since 78cea190 a companion's file that cannot be read is a throw there, no longer a missing file.
    sequence('stored','fn sure_read(', 'app.device.Disk.checked_read(name) else { fail unread() }', 'fn slot_file(', 'sure_read(file_of(slot)?)?', 'fn held_decoy(', 'if real.decoy || real.decoy_slot == 0 { return .None }', 'let .Some(blob) = slot_file(real.decoy_slot)? else { return .None }', 'try { .Some(load_from(real.decoy_slot, blob, real.name, true)?) } catch { e => if is_damaged(real.decoy_slot, blob) { .None } else { fail e } }')
    pair('rotate_attempt','decoy companion_fault',
        '''if decoy != 0 { return 0 }
    1''',
        '''if decoy != 0 { return 0 }
    if companion_fault > 1 { return 0 }
    1''',
        'if decoy == 0 { ret == 1 } else { ret == 0 }',
        'if decoy != 0 || companion_fault > 1 { ret == 0 } else { ret == 1 }',
        'if decoy == 0 && companion_fault > 1 { !ret } else { ret }')
    sequence('Storage','func confirm(_ ids:', 'guard var k = _kept else { return false }', 'guard let ids else { _kept = nil; return true }', 'guard !k.pending.isDisjoint(with: ids) else { return false }', 'k.pending.subtract(ids)', '_kept = k.pending.isEmpty ? nil : k')
    sequence('keychange','fn Stored.confirm(', 'let .Some(p) = s.prev() else { return false }','p.pending.retain { x => !all.contains(x) }','else { p.pending = [] }','if p.pending.len() == n { return false }', 's.put_prev(p.bytes, p.pending)')
    pair('confirmed','pending all overlap',
        '''if pending == 0 { return 0 }
    if all != 0 { return 1 }
    if overlap == 0 { return 0 }
    1''',
        '''if pending == 0 { return 0 }
    if all == 0 && overlap == 0 { return 0 }
    1''',
        'if pending != 0 && (all != 0 || overlap != 0) { ret == 1 } else { ret == 0 }')
    sequence('Storage','func copy(_ v: StoredVault, to newSlot:', 'guard !v.isDecoy, newSlot.tag() != v.slot.tag() else { return }', 'try save(moved)', 'func dropOld(', 'guard !v.isDecoy, newSlot.tag() != v.slot.tag(),', 'fileExists(atPath: url(newSlot).path)', 'fileExists(atPath: url(v.slot).path)', 'io.withLock {', 'try? FileManager.default.removeItem(at: url(v.slot))')
    sequence('devices','fn copy_to(', 'if s.decoy || same_slot(slot, s.slot)? { return }','s.write_at(s, slot)?','fn drop_old(', 'if s.decoy || same_slot(slot, s.slot)? || app.device.Disk.read(app.stored.file_of(slot)?).is_none() { return }','app.device.Disk.remove(app.stored.file_of(s.slot)?)','app.stored.level()')
    pair('rename_copy','decoy same',
        '''if decoy == 0 && same == 0 { return 1 }
    0''',
        '''if decoy != 0 || same != 0 { return 0 }
    1''',
        'if decoy == 0 && same == 0 { ret == 1 } else { ret == 0 }')
    pair('unlink_attempt','authorized destination old',
        '''if authorized != 0 && destination != 0 && old != 0 { return 1 }
    0''',
        '''if authorized == 0 || destination == 0 { return 0 }
    1''',
        'if authorized == 0 { ret == 0 } else if destination == 0 { ret == 0 } else if old == 0 { ret == 0 } else { ret == 1 }',
        'if authorized == 0 { ret == 0 } else if destination == 0 { ret == 0 } else { ret == 1 }',
        'if authorized != 0 && destination != 0 && old == 0 { !ret } else { ret }')
elif group=='fields':
    sequence('Storage','func save(_ v: StoredVault)', 'if let b = v.backup.json() { j["backup"] = b }','if let newer {', 'for k in ["names", "addrs", "tcs", "tcs_at", "key_unchecked", "spare_unchecked", "prev"] { j[k] = newer.slot[k] }', 'if !v.isDecoy, let e = v.keyCheck.epoch, e == v.share.epoch()', 'if !v.isDecoy, let e = v.spareCheck.epoch, e == v.share.epoch()', 'k.share.epoch() < v.share.epoch()')
    sequence('stored','fn load_from(', 's.key_unchecked = number_at(d, "key_unchecked")','s.spare_unchecked = number_at(d, "spare_unchecked")','for k in ["addrs", "tcs", "tcs_at", "backup", "alone", "prev", "held_from", app.ended.FIELD] {','s.others.push((k.clone()', 'fn Stored.sealed_in(', 'if !s.decoy {','if keys.key_unchecked is .Some(e) && e == epoch', 'if keys.spare_unchecked is .Some(e) && e == epoch', 'for o in keys.others { field(mut b, o.0); b.push_str(o.1) }')
    # Marker provenance, even if both values happen to coincide.
    pair('backup_marker','newer',
        '0',
        'if newer != 0 { return 1 }\n    0',
        'ret == 0',
        'if newer != 0 { ret == 1 } else { ret == 0 }',
        'if newer != 0 { !ret } else { ret }')
    # eligible stands for non-decoy at the selected share's current epoch.
    pair('flag','newer present eligible',
        '''if newer != 0 {
        if present != 0 { return 1 }
        return 0
    }
    if eligible != 0 && present != 0 { return 1 }
    0''',
        '''if eligible == 0 { return 0 }
    if present != 0 { return 1 }
    0''',
        'if newer != 0 { if present != 0 { ret == 1 } else { ret == 0 } } else if eligible != 0 && present != 0 { ret == 1 } else { ret == 0 }',
        'if eligible == 0 { ret == 0 } else if present != 0 { ret == 1 } else { ret == 0 }',
        'if newer != 0 && present != 0 && eligible == 0 { !ret } else { ret }')
    pair('prior_field','newer present older',
        '''if present == 0 { return 0 }
    if newer != 0 || older != 0 { return 1 }
    0''',
        '''if present != 0 { return 1 }
    0''',
        'if present == 0 { ret == 0 } else if newer != 0 { ret == 1 } else if older != 0 { ret == 1 } else { ret == 0 }',
        'if present != 0 { ret == 1 } else { ret == 0 }',
        'if newer == 0 && present != 0 && older == 0 { !ret } else { ret }')
else:
    raise ValueError(group)
(pkg/'body.blood').write_text('\n'.join(body))
(pkg/'specs/slot_spec.blood').write_text('\n'.join(specs))
Path('slot_'+group+'.names').write_text('\n'.join(names)+'\n')
