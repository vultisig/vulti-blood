"""Check pinned Rust, Swift and Blood files and project paired decisions to pCIC."""
import hashlib, os, re, subprocess, shutil, sys
from pathlib import Path
root, group = Path(sys.argv[1]), sys.argv[2]
here = Path(__file__).resolve().parent
rev = '3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8'
repo = Path(os.environ.get("VULTI_RUST") or sys.exit("Set VULTI_RUST to a clone of github.com/vultisig/vulti that holds 3f6bfc16"))
for package in ('vault','actlog'):
    if not re.search('^vulti-core = .*rev = "'+rev+'"', (root/f'harness-{package}/Cargo.toml').read_text(), re.M):
        raise ValueError(package)
files = {}
for row in (here/'sources.sha256').read_text().splitlines():
    digest, path = row.split()
    raw = (subprocess.check_output(['git','-C',str(repo),'show',rev+':'+path])
           if path.startswith(('apple/','crates/')) else (root/path).read_bytes())
    if hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError('Review source before rebuilding: '+path)
    files['rust' if path.startswith('crates/') else Path(path).stem] = raw.decode()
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

if group == 'exchange':
    # Extract exact kind lists, checking common and distinct enum spellings.
    tags='UNLOCK DEVICE_ADDED GET_NONE GET_REFUSED RENAMED GET FILL ADD EDIT'.split()
    for tag in tags:
        sequence('rust',f'pub const {tag}: &str = "{tag.lower()}";')
        sequence('activity',f'pub const {tag}: str = "{tag.lower()}"')
    def kinds(names):
        return ' || '.join('k == '+str(tags.index(t)+1) for t in names)
    def block(file,name):
        return files[file].split('fn '+name+'(',1)[1].split('\n}',1)[0]
    def rs(name):
        return [kinds(re.findall(r'kind::(\w+)',line)) for line in block('rust',name).split('=>') if 'kind::' in line]
    def bl(name):
        return [kinds(re.findall(r'k == (\w+)',line)) for line in block('activity',name).splitlines() if 'k ==' in line]
    sequence('rust','fn shows_in_decoy(', 'true', 'hosts.contains(&site_key(&e.site)) || names.contains(&e.site.trim().to_lowercase())','_ => false,','let natives:', '.filter(|e| !is_copy(&key, &e.id))','let back:', '.filter(|e| !r_ids.contains(e.id.as_str()) && !from_box(&e.kind))','e.in_decoy = true;', '.filter(|e| !e.deleted && e.file.is_none())','!e.in_decoy && !d_ids.contains(e.id.as_str()) && shows_in_decoy(e, &hosts, &names)','id: copy_id(&key, &e.id)', '..e.clone()')
    sequence('activity','fn shows_in_decoy(', '{ return true }','return hosts.contains(site_key(e.site)) || names.contains(folded(e.site))','false','for e in d_all {','if is_copy(key, e.id) { continue }','desired.push(e.dup())','if !r_ids.contains(e.id) && !from_box(e.kind) {','b.in_decoy = true','back.push(move b)','if e.deleted || e.file.is_some() { continue }','if e.in_decoy || d_ids.contains(e.id) || !shows_in_decoy(e, hosts, names) { continue }','let c = e.dup()', 'c.id = copy_id(key, e.id)','desired.push(move c)')
    # Collapse the equal-action cases separately for each predicate. Validate
    # both source partitions before assigning their compact discriminants.
    def visible(src):
        always,sites=src('shows_in_decoy')
        if always != kinds(tags[:5]) or sites != kinds(tags[5:7]):
            raise ValueError('visibility cases')
        return 'if k == 1 { return 1 }\n    if k == 2 { if host != 0 || namehit != 0 { return 1 } }\n    0'
    pair('visibility','k host namehit',visible(rs),visible(bl),
         'if k == 1 { ret == 1 } else { if k == 2 && (host != 0 || namehit != 0) { ret == 1 } else { ret == 0 } }',ref='rust_')
    def boxed(src):
        test,=src('from_box')
        if test != kinds('GET GET_NONE GET_REFUSED FILL ADD EDIT DEVICE_ADDED'.split()):
            raise ValueError('boxed cases')
        return 'if k == 1 { 1 } else { 0 }'
    pair('boxed','k',boxed(rs),boxed(bl),'if k == 1 { ret == 1 } else { ret == 0 }',ref='rust_')
    rust_filter=expression('rust','            !e.in_decoy && ', '\n', [('!d_ids.contains(e.id.as_str())','duplicate == 0'),('shows_in_decoy(e, &hosts, &names)','allowed != 0')])
    blood_skip=expression('activity','if e.in_decoy || d_ids.contains(e.id) ', ' { continue }', [('!shows_in_decoy(e, hosts, names)','allowed == 0')])
    pair('copies','marked duplicate allowed payload',
         'if marked == 0 && '+rust_filter+' { payload } else { 0 }',
         'if marked != 0 || duplicate != 0 '+blood_skip+' { return 0 }\n    payload',
         'if marked == 0 && duplicate == 0 && allowed != 0 { ret == payload } else { ret == 0 }',ref='rust_')
    pair('back','copied present boxedflag',
         'if copied == 0 && present == 0 && boxedflag == 0 { 1 } else { 0 }',
         'if copied != 0 { return 0 }\n    if present == 0 && boxedflag == 0 { return 1 }\n    0',
         'if copied == 0 && present == 0 && boxedflag == 0 { ret == 1 } else { ret == 0 }',ref='rust_')
    emit('never_echo','copied present boxedflag duplicate allowed payload',
         'let mark = blood_back(copied, present, boxedflag)\n    if mark == 0 { return 0 }\n    blood_copies(mark, duplicate, allowed, payload)', 'ret == 0')
    emit('hidden_lookup','k marked duplicate payload',
         'let allowed = blood_visibility(k, 0, 0)\n    blood_copies(marked, duplicate, allowed, payload)',
         'ret == 0',pre='k == 2')
elif group == 'held':
    sequence('AppModel','func get(_ site: String, decoy: Bool = false)', 'let got = decoy ? try await quick.findDecoy(site: site) : try await quick.findWithFiles(site: site, refresh: refresh)')
    sequence('QuickTier','appendingPathComponent("quick-decoy.bin")', 'func findDecoy(', 'try allowed()', 'try await auth.authenticate(', '[(load(decoyURL), false)]','stores += loadTagged().filter(\\.shared)', 'let found = try stores.flatMap', 'f.shared = s.shared; f.recent = false;', 'return found','let decoy = entries.filter { decoyIds.contains($0.id) }','c.retiredAt = 0;', 'try Self.write(decoy, key.provider(grant), memo: memo, to: decoyURL)')
    sequence('quick','const STORE: str = "quick.bin"','const DECOY: str = "quick-decoy.bin"', 'fn decoy_of(', 'if !d.shown.is_empty()', 'if !e.deleted && d.shown.contains(e.id)', 'x.retired_at = 0; all.push(move x)', 'fn decoy_store(', 'none.push_u32_le(0)', 'app.places.put(DECOY, made(halves.view_of()[1..], none, memo, w.unlocked)?)','pub fn find(q:', 'look(STORE, q)?', 'pub fn find_decoy(q:', 'look(DECOY, q)?', 'for f in [STORE, DECOY] { let _ = app.device.Disk.read(f) }', 'let all = find_in(own, q)?', 'let theirs = find_in(app.member.store_now(), q)?', 'x.shared = true; x.recent = false; all.push(move x)', 'let .Some(b) = app.device.Disk.read(file) else { return [] }')
    sequence('items','.GetDecoy => s.look_up(true)')
    sequence('work','fn App.look_up(', 'if s.is_running("get") { return }','s.drop_found()','s.start(.App, .Get { site, q, reason, now: s.now, decoy })','fn App.got_it(', 'let .Some(found) = move got else { return }', 'if !s.at_locked_home() || s.fields[GET].value.trim() != site { app.quick.wipe(mut all); return }', 's.drop_found()', 's.got = .Some(if decoy { all } else { lately_first(s, move all) })')
    sequence('jobs','s.got_it(site, move found, decoy)', 'if !app.device.Keys.person(reason) { return .Got { site, found: .None, decoy } }','if !decoy { let _ = app.accounts.refresh(now) }','.Got { site, found: .Some(move all), decoy }')
    pred=expression('quick','for e in o.contents.entries { if ',' { let x = e.twin()', [('!e.deleted','deleted == 0'),('d.shown.contains(e.id)','shown != 0')])
    pair('feed','shown deleted','if shown != 0 { 1 } else { 0 }',
         f'if {pred} {{ 1 }} else {{ 0 }}',
         'if shown != 0 { ret == 1 } else { ret == 0 }',
         'if shown != 0 && deleted == 0 { ret == 1 } else { ret == 0 }',
         'if shown != 0 && deleted != 0 { !ret } else { ret }')
    route=expression('jobs','let all = if decoy { app.quick.', '\n', [('find_decoy(q)?','companion'),('app.quick.find(q)?','ordinary')])
    pair('route','held ordinary companion','if held != 0 { companion } else { ordinary }','if held != 0 { '+route, 'if held != 0 { ret == companion } else { ret == ordinary }')
    # Swift forces the Recent bit off on every result, Blood only on shared results.
    pair('recent','shared bit','0','if shared != 0 || bit == 0 { 0 } else { 1 }','ret == 0','if shared != 0 || bit == 0 { ret == 0 } else { ret == 1 }','if shared != 0 || bit == 0 { ret } else { !ret }')
    gets=expression('with_me','fn App.gets(s: App) -> bool { ',' }',[('s.has_main','mainfile != 0'),('s.sharing.ship.is_some()','member != 0')])
    home=expression('locked_forms','fn App.at_locked_home(s: App) -> bool { ',' }',[('!s.open.there()','opened == 0'),('s.screen == .Locked','locked != 0'),('s.gets()',f'({gets})')])
    emit('home','opened locked mainfile member',f'if {home} {{ 1 }} else {{ 0 }}',
         'if opened == 0 && locked != 0 && (mainfile != 0 || member != 0) { ret == 1 } else { ret == 0 }')
    reject=expression('work','app.throttle.record(!all.is_empty())\n    if ',' { app.quick.wipe(mut all); return }',[('!s.at_locked_home()','homeflag == 0'),('s.fields[GET].value.trim() != site','current != asked')])
    order=expression('work','s.got = .Some(if decoy { ',')\n',[('lately_first(s, move all)','ranked'),('all','results')])
    emit('deliver','old foundflag homeflag current asked held results ranked',
         f'if foundflag == 0 {{ return old }}\n    if {reject} {{ return old }}\n    if held != 0 {{ '+order,
         'if foundflag != 0 && homeflag != 0 && current == asked { if held != 0 { ret == results } else { ret == ranked } } else { ret == old }')
    emit('held_step','old foundflag opened locked mainfile member current asked ordinary companion ranked',
         '''let results = blood_route(1, ordinary, companion)
    let at = home(opened, locked, mainfile, member)
    deliver(old, foundflag, at, current, asked, 1, results, ranked)''',
         'if foundflag != 0 && opened == 0 && locked != 0 && (mainfile != 0 || member != 0) && current == asked { ret == companion } else { ret == old }')
    # One private, non-shared row, absent from the previous display. The
    # caller supplies any potential query match if that row was indexed.
    emit('held_private','shown deleted payload foundflag opened locked mainfile member current asked ordinary ranked',
         '''let indexed = blood_feed(shown, deleted)
    let row = if indexed == 0 { 0 } else { payload }
    held_step(0, foundflag, opened, locked, mainfile, member, current, asked, ordinary, row, ranked)''',
         'ret == 0',pre='shown == 0 || deleted != 0')
    (pkg/'proofs').mkdir()
    shutil.copyfile(here/'held.proof',pkg/'proofs/held.proof')
    names.append('held_step.history')
else: raise ValueError(group)
(pkg/'body.blood').write_text('\n'.join(body))
(pkg/'specs/decoy_spec.blood').write_text('\n'.join(specs))
Path('decoy_state_'+group+'.names').write_text('\n'.join(names)+'\n')
