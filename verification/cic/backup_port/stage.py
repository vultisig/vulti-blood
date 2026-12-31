"""Check pinned Rust, Swift and Blood files and project paired decisions to pCIC."""
import hashlib, os, re, subprocess, shutil, sys
from pathlib import Path
root, group = Path(sys.argv[1]), sys.argv[2]
here = Path(__file__).resolve().parent
rev = '3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8'
repo = Path(os.environ.get("VULTI_RUST") or sys.exit("Set VULTI_RUST to a clone of github.com/vultisig/vulti that holds 3f6bfc16"))
for package in ('merge','actlog'):
    if not re.search('^vulti-core = .*rev = "'+rev+'"', (root/f'harness-{package}/Cargo.toml').read_text(), re.M):
        raise ValueError(package)
files = {}
for row in (here/'sources.sha256').read_text().splitlines():
    digest, path = row.split()
    raw = (subprocess.check_output(['git','-C',str(repo),'show',rev+':'+path])
           if path.startswith(('apple/', 'crates/')) else (root/path).read_bytes())
    if hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError('Review source before rebuilding: '+path)
    files[path] = raw.decode()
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
def pair(name,args,swift,blood,post,bpost=None,relation='ret',pre='true',ref='rust_'):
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

rust='crates/vulti-core/src/sync.rs'
ffi='crates/vulti-ffi/src/lib.rs'
port='blood/sync/log.blood'
app='blood/ui_app/core/backup.blood'
session='apple/Shared/Core/VaultSession.swift'
swift='apple/Shared/Core/Backup.swift'
sequence(session, 'func restore(head:', 'try unlocked.openBackup(', 'try opened.log.deltaFor(theirSummary: try stored.log.summary())', 'try stored.log.apply(vault: stored.vault, delta: delta)', 'try VaultOps.reconcile(')
sequence(ffi,'pub fn delta_for(&self, their_summary:', 'self.lock().delta_for(&from_blob(&their_summary)?)','pub fn apply(&self, vault: &Vault, delta:', 'self.lock().apply(&vault.0, &from_blob(&delta)?)?', 'pub fn open_backup(', 'self.0.open_backup(&vault.0, &head)?')
sequence(app, 'fn merge(log:', 'vb_mac_vault_log_summary(log, mut out)', 'vb_mac_vault_log_delta_for(from, mine, mut out)', 'vb_mac_vault_log_apply(log, vault, delta, mut out)', 'fn merged(', 'let b = opened(unlocked, v, file[0..end])?', 'merge(log, v, b.log)?')
sequence('mac/blood-ffi/activity.blood','fn open_backup_(', 'actlog.backup.read_header(body, ours)', 'move log_of(move backup)', 'fn log_of(', 'sync.VaultLog { records, retired: b.log.retired, batches, mended: false }')
sequence('mac/blood-ffi/log.blood','l.summary().write_json(mut b)','l.delta_for(theirs).write_json(mut b)', 'let read = sync.Delta.parse(delta)', 'else { try l.apply(v, d) }')
sequence(rust,'pub fn add(&mut self, sealed:', 'if self.retired.contains_key(&id)', 'return false;', 'self.records.insert(id, hex::encode(sealed))', 'pub fn delta_for(&self, theirs:', 'theirs.records.contains(id) || theirs.retired.contains(id)', '|id| theirs.retired.contains(id)', '!has_retired(id)', '!has_record(id)', 'pub fn apply(', 'for (id, sig) in &delta.retired', 'self.retired.insert(id.clone(), sig.clone())', 'if self.records.remove(id).is_some()', 'for blob in &blobs', 'if !self.records.contains_key(&id) && self.add(blob)')
sequence(port,'fn VaultLog.delta_for(', 'records.meets(theirs.records, id) || retired.meets(theirs.retired, id)', 'gone.meets(theirs.retired, id)','!has_retired(id)', '!has_record(id)', 'fn VaultLog.apply(', 'if !held { log.retired.insert(id.clone(), r.value.clone()) }', 'if log.records.remove(id).is_some()', 'for blob in blobs', 'if log.records.contains(id) || log.retired.contains(id) { continue }', 'log.records.insert(id, Held.of(blob))')

if group=='merge':
    # 0 absent, 1 record, 2 retired. Return value is the payload class sent.
    valid='mine <= 2 && source <= 2'
    pair('send','mine source',
        '''if source == 2 && mine != 2 { return 2 }
    if source == 1 && !(mine == 1 || mine == 2) { return 1 }
    0''',
        '''if source == 2 {
        if mine == 2 { return 0 }
        return 2
    }
    if source == 1 {
        if mine == 1 || mine == 2 { return 0 }
        return 1
    }
    0''',
        'if mine < source { ret == source } else { ret == 0 }',pre=valid)
    # Validated delta, with retirements taking effect before records.
    pair('apply','mine source',
        '''if source == 2 { if mine == 2 { return mine }; return 2 }
    if source == 1 && mine != 1 {
        if mine == 2 { return mine }
        return 1
    }
    mine''',
        '''if source == 2 { if mine == 2 { return mine }; return 2 }
    if source == 1 {
        if mine == 1 || mine == 2 { return mine }
        return 1
    }
    mine''',
        'if mine < source { ret == source } else { ret == mine }',pre=valid)
    pair('merge','mine source',
        '''let delta = rust_send(mine, source)
    rust_apply(mine, delta)''',
        '''let delta = blood_send(mine, source)
    blood_apply(mine, delta)''',
        'if mine < source { ret == source } else { ret == mine }',pre=valid)
    emit('repeated','mine source','''let first = blood_merge(mine, source)
    blood_merge(first, source) == first''','ret','bool',valid)
    emit('order','mine source','''let forward = rust_merge(mine, source)
    let reverse = blood_merge(source, mine)
    forward == reverse''','ret','bool',valid)
    (pkg/'proofs').mkdir()
    shutil.copyfile(here/'merge.proof',pkg/'proofs/merge.proof')
    names.extend(['same_merge.history','blood_merge.monotone','blood_merge.retired','blood_merge.delivered','blood_merge.covered','same_merge.reordered'])
elif group=='validate':
    sequence(rust,'pub const BATCH_IDS: usize = 1024;', 'const IN_BATCH: &str = "b:";', 'pub fn apply(&mut self,', 'if *b != batch.id()', 'if !self.batches.contains_key(b)', 'batch.verify(vault)?', 'checked.insert(b.clone())', 'let b = value.strip_prefix(IN_BATCH).ok_or(Error::BadRetirement)?', '.get(b)', '.or_else(|| self.batches.get(b))', 'if !checked.contains(b) && !self.batches.contains_key(b)', 'if batch.ids.binary_search(id).is_err()', 'hex::decode(b).map_err(', '// Nothing fails from here on.', 'Some(held) if batch.ids.len() > BATCH_IDS && held.ids.len() <= BATCH_IDS', 'Some(held) => (held.ids.len(), now) < (batch.ids.len(), b.as_str())')
    sequence(port,'pub const BATCH_IDS: u64 = 1024','const IN_BATCH: str = "b:"','fn VaultLog.apply(', 'if batch_id(m) != b { fail .BadRetirement }','if !log.batches.contains(b) { batch.verify(m, vault)? }','if bad is .Some(e) { fail e }', 'match batch_of(r.value)', 'match delta.batches.get_view(b.to_owned())', '.Some(batch) => lists(batch.ids, id)', '.None => match log.batches.get_view(b.to_owned())', 'if !good { bad = .Some(.BadRetirement) }', 'if bad is .Some(e) { fail e }','let b = unhex(r)', 'else { fail MALFORMED }','// Nothing fails from here on.', 'let (mine, theirs) = (held.ids.len(), batch.ids.len())')
    pair('batch','identical cached signed',
        '''if identical == 0 { return 0 }
    if cached == 0 && signed == 0 { return 0 }
    1''',
        '''if identical == 0 { return 0 }
    if cached == 0 {
        if signed == 0 { return 0 }
    }
    1''',
        'if identical == 0 { ret == 0 } else if cached != 0 { ret == 1 } else if signed == 0 { ret == 0 } else { ret == 1 }')
    # 0 missing, 1 present without this ID, 2 present and lists it.
    pair('listing','prefix supplied cached',
        '''if prefix == 0 { return 0 }
    let chosen = if supplied != 0 { supplied } else { cached }
    if chosen == 0 { return 0 }
    if supplied == 0 && cached == 0 { return 0 }
    if chosen == 2 { return 1 }
    0''',
        '''if prefix == 0 { return 0 }
    if supplied != 0 {
        if supplied == 2 { return 1 }
        return 0
    }
    if cached == 2 { return 1 }
    0''',
        'if prefix == 0 { ret == 0 } else if supplied == 0 { if cached == 2 { ret == 1 } else { ret == 0 } } else if supplied == 2 { ret == 1 } else { ret == 0 }')
    pair('admit','batches retirements blobs',
        '''if batches == 0 { return 1 }
    if retirements == 0 { return 2 }
    if blobs == 0 { return 3 }
    0''',
        '''if batches == 0 { return 1 }
    if retirements == 0 { return 2 }
    if blobs == 0 { return 3 }
    0''',
        'if batches == 0 { ret == 1 } else if retirements == 0 { ret == 2 } else if blobs == 0 { ret == 3 } else { ret == 0 }')
    oversized=expression(port,'let (mine, theirs) = (held.ids.len(), batch.ids.len())\n                    if ', ' {',[]).replace('BATCH_IDS','1024')
    order=expression(port,'false\n                    } else {\n                        ', '\n                    }', [('std.text.cmp(now, b) == .Less','lower != 0')])
    pair('promote','mine theirs lower',
        '''if theirs > 1024 && mine <= 1024 { return 0 }
    if mine < theirs { return 1 }
    if mine == theirs && lower != 0 { return 1 }
    0''',
        f'''if {oversized} {{ return 0 }}
    if {order} {{ return 1 }}
    0''',
        'if theirs > 1024 && mine <= 1024 { ret == 0 } else if mine < theirs { ret == 1 } else if mine == theirs && lower != 0 { ret == 1 } else { ret == 0 }')
elif group=='files':
    sequence(rust,'let blobs: BTreeSet<String> = live', '.filter_map(|e| e.file.as_ref())', '.map(|f| f.blob.clone())', 'out.blobs = blobs.into_iter().collect()')
    sequence(swift,'func backupFiles()', 'let ids = Set(contents.blobs)', 'blob($0.blob) != nil','uniquingKeysWith: { a, _ in a }', 'unique.values.reduce(0, +)', 'func backup(withFiles:', 'if withFiles {', 'for id in contents.blobs', 'if let b = blob(id)', 'size: UInt64(b.count)', 'else { missing += 1 }', 'try unlocked.backupHeader(', 'for (_, b) in blobs { data.append(b) }','static func restore(from url:', 'var result = try await session.restore(', 'let missing = await session.missing', 'for b in result.blobs', 'guard let blob = try read(h, Int(b.size)), fileBlobId(blob: blob) == b.id else { throw BackupError.cutShort }','if missing.contains(b.id)', 'try await session.store(blob: blob, id: b.id)', 'result.files += 1')
    sequence(session,'private static func missing(', 'Set(blobs.missing(c.blobs))','func store(blob:', 'guard let blobs = store?.blobs, missing.contains(id) else { return }','try blobs.write(id, blob)','publish()', 'func restore(head:', 'let had = Set(contents.entries.map(', 'added: result.entries.filter { !had.contains($0.id) }.count')
    sequence('apple/Shared/Core/BlobStore.swift','func has(', 'FileManager.default.fileExists(', 'func missing(', 'ids.filter { !has($0) }')
    sequence(app,'fn blob(id:', 'if is_blob(id) { app.device.Disk.read("blobs/$id") }','fn blobs(entries:', 'if e.deleted { continue }','if e.file is .Some(f) { if seen.insert(f.blob.clone())', 'fn held(', 'if blob(b.0).is_none() { continue }', 'size = if size > std.u64.MAX - b.1 { std.u64.MAX } else { size + b.1 }','fn read(ids:', 'match app.device.Disk.checked_read("blobs/$id") {', '.Some(.Some(x)) => { r.blobs.push((id.clone(), x)); continue }', '.None => { r.unread += 1 }', 'r.missing += 1','fn seal(', 'list.push_u64_le(held.blobs[i].1.len())', 'data.push_bytes(head)', 'data.push_bytes(held.blobs[i].1)', 'fn make(', 'if with_files { read(ids(o.contents.entries)) } else { Read {} }','fn Merged.done(', 'if !had.contains(e.id) { r.added += 1 }','wanted: ids(o.contents.entries)', 'fn files_in(', 'if x.1 > file.len() - at { return (n, true) }', 'if (std.text.from_utf8_slice(id) ?? "") != x.0 || !is_blob(x.0) { return (n, true) }','if !rest.wanted.contains(x.0) || blob(x.0).is_some() { continue }','if !app.device.Disk.write("blobs/${x.0}", data)', 'n += 1')
    # held == 0: the blob is not here, or (since c2df6465) cannot be read: read counts both as missing.
    # The pair is of read and make. seal_over, which the backup screen calls, refuses where one
    # could not be read: no pair is of that.
    pair('collect','include held',
        '''if include != 0 {
        if held != 0 { return 1 }
        return 2
    }
    0''',
        '''if include == 0 { return 0 }
    if held == 0 { return 2 }
    1''',
        'if include == 0 { ret == 0 } else if held == 0 { ret == 2 } else { ret == 1 }',ref='swift_')
    size=expression(app,'size = if size > ','\n    }',[('b.1 {','bytes {'),('b.1 }','bytes }')]).replace('std.u64.MAX','18446744073709551615')
    pair('total','size bytes',
        'size + bytes', 'if size > '+size,
        'ret == size + bytes', pre='size <= 18446744073709551615 - bytes',ref='swift_')
    pair('added','count existed',
        'if existed == 0 { count + 1 } else { count }',
        'if existed != 0 { return count }\n    count + 1',
        'if existed == 0 { ret == count + 1 } else { ret == count }',
        pre='count < 9223372036854775807',ref='swift_')
    # Authenticated header with unique valid IDs and stable contents.
    pair('check_file','fits digest',
        '''if fits != 0 && digest != 0 { return 1 }
    0''',
        '''if fits == 0 { return 0 }
    if digest == 0 { return 0 }
    1''',
        'if fits != 0 && digest != 0 { ret == 1 } else { ret == 0 }',ref='swift_')
    # On a valid blob, distinguish existing-but-unreadable files.
    pair('write','wanted existing readable',
        '''if wanted != 0 && existing == 0 { return 1 }
    0''',
        '''if wanted == 0 || readable != 0 { return 0 }
    1''',
        'if wanted == 0 { ret == 0 } else if existing == 0 { ret == 1 } else { ret == 0 }',
        'if wanted == 0 { ret == 0 } else if readable != 0 { ret == 0 } else { ret == 1 }',
        'if wanted == 0 { ret } else if existing == 0 { if readable == 0 { ret } else { !ret } } else if readable == 0 { !ret } else { ret }',ref='swift_')
elif group=='search':
    sequence(rust, 'theirs.records.contains(id) || theirs.retired.contains(id)', 'if batch.ids.binary_search(id).is_err()')
    sequence(port,'fn Walk.meets(', 'while w.at < list.len()', 'match std.bytes.cmp(list.at(w.at), id)', '.Less => { w.at = w.at + 1 }', '.Equal => { return true }', '.Greater => { return false }', 'fn lists(ids:', 'let size = ids.len()', 'if size == 0 { return false }','let base: u64 = 0','while size > 1 {','ids[base] == id')
    # Keep both arithmetic assignments directly from the port's search loop.
    body_step=expression(port, 'while size > 1 {\n        ', '\n    }', [('std.text.cmp(ids[base + half], id) != .Greater','pivot <= key')])
    half,branch,shrink=body_step.splitlines()
    valid='size > 1 && base <= 18446744073709551615 - size'
    emit('shrink','size',half+'\n    '+shrink.strip().replace('size = ',''),
        'ret >= 1 && ret < size && ret + size / 2 == size',pre='size > 1')
    emit('probe','base size',half+'\n    base + half',
        'ret == base + size / 2 && ret > base && ret < base + size',pre=valid)
    emit('advance','base size pivot key',
        'let start = base\n    '+half+'\n    '+branch.strip().replace('base =','start =')+'\n    start',
        'if pivot <= key { ret == base + size / 2 } else { ret == base }',pre=valid)
    # Array values are strictly increasing. A present key's index dictates
    # the branch. Instantiate rank labels as both pivot and key.
    emit('preserve','base size index',
        '''let middle = probe(base, size)
    let next = advance(base, size, middle, index)
    let n = shrink(size)
    next <= index && index < next + n && next + n <= base + size''',
        'ret','bool',valid+' && base <= index && index < base + size')
    emit('last','base index', 'base == index','ret','bool',
        'base < 18446744073709551615 && base <= index && index < base + 1')
    cursor=expression(port,'.Less => { w.at = ',' },',[('w.at','cursor')])
    emit('walk','cursor target count',cursor,'ret == cursor + 1 && ret <= target && ret < count',
        pre='cursor < target && target < count')
else:
    raise ValueError(group)
(pkg/'body.blood').write_text('\n'.join(body))
(pkg/'specs/backup_spec.blood').write_text('\n'.join(specs))
Path('backup_'+group+'.names').write_text('\n'.join(names)+'\n')
