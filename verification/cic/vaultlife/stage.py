"""Stage one group of checked source projections in an isolated Blood workspace."""
from pathlib import Path
import hashlib
import re
import shutil
import sys
sys.dont_write_bytecode = True
from upstream import originals, constants as original_constants
from reference import translate

root, group = Path(sys.argv[1]), sys.argv[2]
here = Path(__file__).resolve().parent
pkg = Path('apps/vproof')
spec = pkg / 'specs'
spec.mkdir(parents=True)
shutil.copyfile(here / 'package.blood', pkg / 'package.blood')
reference = translate(original_constants(originals(root)))
body = ['namespace vproof']
names = []
pins = dict(line.split() for line in (here/'source.sha256').read_text().splitlines())


def read(path):
    file = root / 'blood' / (path + '.blood')
    if hashlib.sha256(file.read_bytes()).hexdigest() != pins[path]:
        sys.exit('Review changed vault lifecycle source: ' + path)
    return file.read_text()


def method(source, name):
    i = source.index('fn ' + name + '(')
    first = source[i:source.index('\n', i)]
    return source[i:source.index('\n}', i)+2] if first.endswith('{') else first


def single(source, prefix):
    line, = [line.strip() for line in source.splitlines() if line.strip().startswith(prefix)]
    return line


def between(source, left, right):
    if source.count(left) != 1:
        raise ValueError(left)
    start = source.index(left) + len(left)
    return source[start:source.index(right, start)]


def replace(text, *pairs):
    for a, b in pairs:
        if a not in text:
            raise ValueError(a)
        text = text.replace(a, b)
    return text


def constants(source, identifiers):
    for key in identifiers.split():
        line, = re.findall(r'^.*?const ' + key + r': [^\n]+', source, re.M)
        body.append(line)


def check(name, args, impl, ret='bool', pre=''):
    post = reference[name]
    if impl is not None:
        body.append(f'fn {name}({args}) -> {ret} {{\n    {impl}\n}}')
    names.append(name + '.verified')
    safe = name.replace('.', '_')
    attr = f'pre: pre_{safe}, ' if pre else ''
    cond = f'priv fn pre_{safe}({args}) -> bool {{ {pre} }}' if pre else ''
    (spec/(safe+'_spec.blood')).write_text(f'''namespace vproof
{cond}
priv fn post_{safe}({args}, ret: {ret}) -> bool {{ {post} }}
@derive(Copy)
@verify.Contract(target: {name}, {attr}post: post_{safe}, total: true)
priv struct {safe.title().replace('_','')}Spec {{}}
''')


def formation():
    setup = read('ui_app/core/setup')
    keys = read('ui_app/core/keys')
    constants(read('emergency/emergency'), 'EMERGENCY_ID')
    body.append(single(setup, 'const K:').replace('emergency.', ''))
    for f in ['two: bool = false', 'me: u8 = 0']:
        single(setup, f)
    check('other_id','two: bool, me: u8',
          method(setup,'Setup.other').split('-> u8 { ')[1][:-2].replace('s.', ''),'u8')
    assigned = method(setup, 'Setup.assigned')
    tests = [line.split('if ')[1].split(' { fail')[0] for line in assigned.splitlines() if 'fail bad(' in line]
    a, b, c = tests
    c = replace(c, ('s.two', 'two'), ('s.me', 'id.to_u8()'))
    set_two = single(assigned,'s.two = ').replace('s.two', 'two')
    check('assigned', 'id: u64, specified: bool, n: u64, initial: bool',
          f'''if {a} {{ return false }}
    let two = initial
    if specified {{
        if {b} {{ return false }}
        {set_two}
    }}
    if {c} {{ return false }}
    true''', pre='!initial')
    host = method(setup,'Setup.made_of')
    ready = between(host, 'if held(s.ready, n) || ', ' { fail unexpected(m) }')
    ready = replace(ready, ('held(s.for_me, n)', 'mine'), ('s.two','two'), ('held(s.for_key, n)', 'key'))
    check('ready', 'duplicate: bool, mine: bool, two: bool, key: bool',
          f'if duplicate || {ready} {{ return false }}\n    true')
    trigger = between(host, 'if s.ready.len()', ' { s.create(now)? }')
    check('create_ready', 'ready_count: u64, sides: u64, pieces: u64',
          'ready_count' + replace(trigger, ('s.sides.len()', 'sides'), ('s.for_me.len()', 'pieces')))
    share = between(host, '"share" => {', '        "ready" =>')
    head = between(share, 'if s.dealings.len()', ' { fail unexpected(m) }')
    sender = between(share, 'if m.num("from")?', ' { fail no("share sender") }')
    addressed = between(share, 'if !s.two', ' { fail no("share to") }')
    target = replace(addressed, ('m.num("to")?', 'to'), ('held(s.for_key, n)','key'))
    check('host_share', 'deals: u64, sender: u64, n: u8, named: bool, to: u64, mine: bool, two: bool, key: bool',
          f'''if deals{head} {{ return false }}
    if sender{sender} {{ return false }}
    if !named {{ if mine {{ return false }} }} else {{
        if !two{target} {{ return false }}
    }}
    true''', pre='deals == 3')
    guest = method(setup,'Setup.pieced')
    source = between(guest, 'if m.has("to")', ' { fail no("host share sender") }')
    source = replace(source, ('s.two','two'), ('held(s.for_me, f.to_u8())','duplicate'))
    check('guest_share', 'named: bool, f: u64, two: bool, duplicate: bool',
          f'if named{source} {{ return false }}\n    true', pre='two || (!duplicate && !named)')
    peer = between(guest, 'if p.t() != "share"', ' { fail no("peer share") }')
    peer = replace(peer, ('p.num("from")?', 'sender'), ('held(s.for_me, s.other())', 'duplicate'), ('s.other().to_u64()', 'expected.to_u64()'))
    check('guest_peer', 'two: bool, piece: bool, sender: u64, expected: u8, duplicate: bool',
          f'''if two {{ return false }}
    if !piece{peer} {{ return false }}
    true''', pre='!two && !duplicate')
    alone = method(keys,'alone')
    agreement = between(alone,'if public_key(a.code)? != key', ' { fail app.call.Fault')
    check('one_device_agreement', 'code_matches: bool, spare_matches: bool',
          'if !code_matches'+replace(agreement, ('public_key(spare)? != key','!spare_matches'))+' { return false }\n    true')
    last = between(method(setup,'Setup.lasted'), 'if app.call.flag(', ' { fail no("emergency key") }')
    check('guest_key', 'two: bool, id: u8, agrees: bool',
          'if !two { return false }\n    if id'+replace(last.split(')?',1)[1], ('app.keys.public_key(s.emergency)? != app.keys.public_key(s.share)?','!agrees'))+' { return false }\n    true')

def combining():
    vault = read('vault/merge')
    copy = read('merge/merge')
    for name in ('merge_versions', 'take_newest', 'newest_change', 'compact', 'algorithm', 'stamp'):
        if method(vault,name).replace('vault.', 'merge.') != method(copy,name):
            raise ValueError('Merge implementations diverged: ' + name)
    body.extend([single(read('vault/entry'), '@derive(Copy, Eq) pub enum Algorithm'),
                 method(vault,'algorithm').replace('vault.entry.', '')])
    check('algorithm','a: Algorithm',None,'u8')
    compare = between(method(vault,'newest_change'), 'if ', ' { best = i }')
    compare = replace(compare,('order(versions[best], versions[i], field) != .Greater','prefer'))
    check('replace_field','a: u64, b: u64, prefer: bool', compare)
    check('winner','a: u64, b: u64, prefer: bool', 'if '+compare+' { b } else { a }','u64')
    merge = method(vault,'merge_versions')
    check('include_version','deleted: bool, other_deleted: bool, same: bool',
          'if deleted { return false }\n    '+replace(between(merge,'for o in others {\n        if ', ' {'), ('o.deleted','other_deleted'),('o.id == newest.id','same')))
    oldest = single(merge,'if v.created_at != 0')
    check('birth','oldest: u64, candidate: u64',
          'let created_at = oldest\n    '+oldest.replace('v.created_at','candidate')+'\n    created_at','u64')
    change = between(merge,'if !same(versions[best], newest, i)', ' { break false }')
    check('field_missing','same: bool, values_only: bool, equal_stamp: bool',
          '!same'+replace(change,('times[best].at[i] != times[0].at[i]','!equal_stamp')))
    done = between(merge,'if has_all && !values_only {', '    }\n    if has_all')
    check('merge_needed','all_fields: bool, values_only: bool, same_birth: bool, same_history: bool',
          'let has_all = all_fields\n    if has_all && !values_only {'+replace('\n        has_all = '+done.split('has_all = ')[1].split('same_past(')[0],('created_at == newest.created_at', 'same_birth'))+'same_history\n    }\n    !has_all')
    stamp = between(method(vault,'take_newest'), 'if at < ', ' { stamps.insert')
    check('keep_stamp','at: u64, before: u64','at < '+stamp.replace('std.u64.MAX','18446744073709551615'))
    compact = between(method(vault,'compact'),'f, s => if ', ' { kept.insert')
    check('compact_read','s: u64, at: u64','if '+compact+' { s } else { at }','u64')


def restore():
    backup = read('actlog/backup')
    reminder = read('ui_app/core/backup')
    constants(backup,'MAX_BLOB VERSION PREAMBLE_LEN MAX_HEADER MAX_PUBLIC')
    constants(reminder,'REMIND_AFTER')
    # Keep the precise order of the preamble decisions. Supply the decoded
    # fields under their original widths and treat every fail as false.
    header = method(backup,'header_len')
    header = replace(header, ('preamble.len()', 'size'),
                     ('std.bytes.load_u64_be(preamble, 0)','magic'),
                     ('std.bytes.load_u32_be(preamble, 8)','version'),
                     ('std.bytes.load_u32_be(preamble, 12)','declared'))
    header = header.split('    if ',1)[1].split('\n    len\n')[0]
    check('preamble','size: u64, magic: u64, version: u32, declared: u32',
          'if '+re.sub(r'fail \.\w+', 'return false',header)+'\n    true')
    parts = between(method(backup,'parts'),'    if head.len()', '\n    PREAMBLE_LEN + 4 + n')
    check('partition','size: u64, len: u64, public_size: u32',
          'if size'+replace(parts,('std.bytes.load_u32_be(head, PREAMBLE_LEN)','public_size'),('fail .NotBackup','return false'))+'\n    true',
          pre='len >= 64 && len <= 268439556')
    same = method(backup,'VaultPublic.same_keys').split('\n')[1].strip()
    check('same_keys','entry: bool, ec: bool, pq: bool',
          replace(same,('a.entry3 == b.entry3','entry'),('a.retire_ec.is(b.retire_ec)','ec'),('a.retire_pq == b.retire_pq','pq')))
    blob = between(method(backup,'check_blobs'),'if ', ' { fail .Malformed }')
    check('blob_entry','valid: bool, size: u64, duplicate: bool',
          'if '+replace(blob,('is_blob_id(b.id)','valid'),('b.size','size'),('seen.contains(b.id)','duplicate'))+' { return false }\n    true')
    read_blobs = method(backup, 'read_blobs')
    # Limit the rewrite to the loop's checked addition and bound, with the
    # hash comparison supplied as a Boolean, then retain the success cursor.
    advance = between(read_blobs,'        if b.size', '\n        let hash')
    advance = replace('if b.size'+advance,('b.size','size'),('rest.len()', 'total'),
                      ('fail .Malformed','return at'), ('fail .NotBackup','return at'))
    check('advance','at: u64, size: u64, total: u64, matches: bool',
          advance+'\n    if !matches { return at }\n    end',
          'u64','at <= total')
    check('blob_accepted','at: u64, size: u64, total: u64, matches: bool',
          advance.replace('return at','return false')+'\n    matches', pre='at <= total')
    check('no_trailer','at: u64, total: u64',
          'if '+between(read_blobs,'    if at != ', ' { fail .NotBackup }').replace('rest.len()','total')+' != at { return false }\n    true')
    check('changed','newest: u64, count: u64, saved_newest: u64, saved_count: u64',
          single(method(reminder,'changed'),'newest != ').replace('m.','saved_'))
    check('due_backup','marked: bool, empty: bool, changed_state: bool, now: u64, at: u64',
          'if !marked { return !empty }\n    '+replace(single(method(reminder,'due'),'changed('), ('changed(k, entries)','changed_state'), ('m.at','at')), pre='at <= 18446744073708946815')


def credentials():
    emergency = read('emergency/emergency')
    keys = read('ui_app/core/keys')
    constants(emergency, 'EMERGENCY_ID SPARE_ID SALT NONCE TAG VERSION VERSION_WITH_SPARE OLD_VERSION OLD_VERSION_WITH_SPARE BODY OLD_BODY HEAD LEN OLD_LEN SEALED_FORMAT OLD_SEALED_FORMAT SEALED_LEN OLD_SEALED_LEN MIN_PASSPHRASE')
    code = between(method(emergency,'seal_emergency_code'),'if ', ' { fail .BadDeviceId')
    check('seal_code','id: u8, length: u64, format: u8',
          'if '+replace(code, ('share.id','id'), ('spare.len()','length'), ('spare[0]','format'))+' { return false }\n    true')
    parser = method(emergency,'parse')
    size = 'let size = '+between(parser,'let size = ','\n    if n != size')
    check('wire_size','v: u8',size+'\n    size','u64')
    final = between(parser,'if n != size',' { return .None }')
    check('wire_gate','n: u64, size: u64, cost: u8',
          'if n < 2 { return false }\n    if n != size'+final.replace('out[1]','cost')+' { return false }\n    true')
    hidden = between(method(emergency,'HiddenKey.open'),'    let now',' { fail .Malformed }')
    check('hidden_format','length: u64, format: u8',
          'let now'+replace(hidden,('sealed.len()','length'), ('sealed[0]','format'))+' { return false }\n    true')
    check('body_size','length: u64','if '+single(method(emergency,'opened_of'),'if body.len()')[3:].split(' { fail')[0].replace('body.len()','length')+' { return false }\n    true')
    check('phrase_gate','n: u64, same: bool',
          'if '+single(method(keys,'problem'),'if n < ')[3:].split(' { return')[0].replace('emergency.', '')+' { return false }\n    if same { return false }\n    true')
    share = method(emergency, 'OpenedKey.share_for')
    if single(emergency, 'pub const KEY_IDS:') != 'pub const KEY_IDS: [u8; 2] = [4, 5]':
        raise ValueError('Review emergency ID search')
    test = between(share,'    if o.epoch',' { fail .EpochMismatch }')
    check('share_id','epoch: u32, current: u32, first: bool, second: bool',
          'if epoch'+test.replace('own.public.epoch','current')+' { return 0 }\n    if first { return EMERGENCY_ID }\n    if second { return SPARE_ID }\n    0','u8')
    both = between(share,'    if o.has_root',' {\n        let public')
    check('root_check','id: u8, has_root: bool, device_root: bool, matches: bool',
          'if id == 0 { return false }\n    if has_root'+both.replace('own.has_root()','device_root')+' { if !matches { return false } }\n    true')
    pair = method(emergency,'restore_pair')
    gate = single(pair,'if a.epoch')[3:].split(' { fail')[0]
    check('restore_order','a: u32, b: u32, forward: bool, reverse: bool',
          'if '+gate.replace('.epoch','')+' { return 0 }\n    if forward { return 1 }\n    if reverse { return 2 }\n    0','u8')
    size = between(method(emergency,'open_emergency_key'), 'let len = ','\n    let spare:').replace('b[0]', 'version')
    check('opened_size','version: u8',size,'u64')

def rotation():
    keychange = read('ui_app/core/keychange')
    # Since the picture-alone change the body is Stored.new_keys_boxed; Stored.new_keys is the one call of it.
    reshared = method(keychange, 'Stored.new_keys_boxed')
    wait = between(reshared, 'for id in pending { if ', ' { waiting.push(id)')
    clear = between(reshared, '    if share_epoch(share)?', ' { waiting = [] }')
    check('pending','id: u8, device: u8, listed: bool, new_epoch: u32, old_epoch: u32',
          'let kept = listed && '+wait.replace('s.device','device')+'\n    if new_epoch'+clear.replace('s.epoch()?','old_epoch')+' { return false }\n    kept')
    confirm = method(keychange, 'Stored.confirm')
    retain = between(confirm,'p.pending.retain { x => ',' } }')
    check('unconfirmed','pending: bool, listed: bool, acknowledged: bool',
          'if !pending { return false }\n    if listed { return '+retain.replace('all.contains(x)','acknowledged')+' }\n    false')
    kept = between(method(keychange,'Stored.put_prev'), '    if ', ' { s.put_other')
    check('previous_share', 'count: u64',
          'if '+kept.replace('pending.is_empty()','count == 0')+' { return false }\n    true')
    confirm_decoy = method(keychange,'Stored.confirmed')
    guard = between(confirm_decoy,'    if s.decoy', ' { return }')
    save = between(confirm_decoy,'        if d.epoch()?', ' { d.save()? }')
    check('decoy_confirm','decoy: bool, slot: u64, found: bool, epoch: u32, requested: u32, changed: bool',
          'if decoy'+guard.replace('s.decoy_slot','slot')+' { return false }\n    if !found { return false }\n    epoch'+replace(save, ('s.epoch()?','requested'), ('d.confirm(ids)','changed')))
    asks = read('ui_app/core/code_asks')
    constants(asks, 'LIFE')
    heard = method(asks, 'Model.heard_owner')
    age = between(heard, 'if a.id != id', ' { continue }')
    guard = '!same'+replace(age, ('a.answered','answered'), ('a.at', 'at'))
    check('answer','same: bool, answered: bool, now: u64, at: u64',
          'if '+guard+' { return false }\n    true', pre='at <= 18446744073709551495')
    check('answer_step','answered: bool, same: bool, live: bool',
          'if '+guard.replace('now >= at + LIFE','!live')+' { return answered }\n    true')
    since = between(method(asks,'Model.any_since'), 'if a.at >= at', ' { return true }')
    check('ask_since','created: u64, at: u64, answered: bool, now: u64',
          'created >= at'+replace(since, ('a.answered','answered'), ('a.at','created')), pre='created <= 18446744073709551495')
    expired = between(method(asks, 'Model.tidy'),'if now >= p.at',' { p.wipe()')
    check('expire_request','now: u64, at: u64','now >= at'+expired, pre='at <= 18446744073709551495')



def records():
    vault = read('vault/public')
    session = read('vault/session')
    match = between(method(vault,'VaultPublic.matches'), '    if ', ' { return false }')
    guard = replace(match, ('v.has_entry_key(parts.entry)','(entry_decoded && entry_same)'),
                    ('same_point(v.retire_ec, parts.retire_ec)','ec_same'))
    check('public_matches','entry_decoded: bool, entry_same: bool, ec_same: bool, pq_decoded: bool, pq_same: bool',
          'if '+guard+' { return false }\n    if !pq_decoded { return false }\n    pq_same')
    same = method(vault,'VaultPublic.same_keys').split('\n')[1].strip()
    check('public_same','entry: bool, ec: bool, pq: bool',
          replace(same,('v.entry3 == other.entry3','entry'),('same_point(v.retire_ec, other.retire_ec)','ec'),('v.retire_pq == other.retire_pq','pq')))
    version = method(session, 'UnlockedVault.cached_version')
    reject = between(version,'        if !u.kept[i].authenticated', ' { continue }')
    compare = between(version,'.Some(b) => ', ', .None => true')
    check('cached','authenticated: bool, same: bool, prior: bool, candidate: u64, best: u64',
          'if !authenticated'+reject.replace('u.kept[i].entry.id != id','!same')+' { return false }\n    if prior { '+
          replace(compare,('u.kept[i].entry.updated_at','candidate'),('u.kept[b].entry.updated_at','best'))+' } else { true }')
    record = method(session,'UnlockedVault.open_record')
    ordered(record, ['u.open_body(', 'let authenticated = record.auth.is_some()', 'if record.auth is .Some(tag)', 'u.verify(', 'Entry.parse(', '(entry, authenticated)'])
    check('record','opened: bool, tag: bool, verified: bool, parsed: bool',
          '''if !opened { return 0 }
    let authenticated = tag
    if tag { if !verified { return 0 } }
    if !parsed { return 0 }
    if authenticated { 2 } else { 1 }''','u8')
    ordered(method(session,'UnlockedVault.open_authored'), ['u.open_body(', 'let .Some(tag) = record.auth else { fail .Decrypt }','u.verify(', 'if bad is .Some(e)', 'fail e', 'std.mem.take(mut record.body)'])
    check('authored','opened: bool, tag: bool, verified: bool',
          'if !opened { return false }\n    if !tag { return false }\n    verified')
    exact = method(session,'UnlockedVault.seal_exact')
    ordered(exact, ['if e.totp is .Some(t)', 'if t.piece != 0', 'fail .BadOtpauth','if e.deleted','e.wipe_history()', 'wipe_text(mut e.login_url)','seal_record('])
    check('persistable','present: bool, piece: u8',
          'if present { if piece != 0 { return false } }\n    true')
    check('tombstone','deleted: bool, history: bool, url: bool',
          'if deleted { return false }\n    history || url')
    body.append(method(session,'is_cosigner'))
    check('is_cosigner','id: u8',None)
    gate = method(session,'UnlockedVault.cosigner_pieces')
    ordered(gate, ['if !is_cosigner(id)', 'if e.deleted','let .Some(t) = e.totp', 'if t.alone || t.fixed', 'let .Some(code) = u.piece(', 'out.push('])
    check('cosigner_piece','id: u8, deleted: bool, present: bool, alone: bool, fixed: bool, available: bool',
          '''if !is_cosigner(id) { return false }
    if deleted { return false }
    if !present { return false }
    if alone || fixed { return false }
    available''')
    ordered(method(session,'UnlockedVault.code_pieces'), ['if me == 0', 'if given.totp is .Some(t)', 'if !t.alone', 'e.wipe_totp()', 'e.totp = move p', 'if card', 'u.card_pieces('])
    ordered(method(session,'UnlockedVault.card_pieces'), ['item.twin_without("cvv", "pin")', 'e.wipe_totp()', 'fixed_value(cvv)', 'e.totp = u.piece_of('])
    check('quick_code','present: bool, alone: bool, piece: bool, card: bool, cvv_piece: bool',
          '''let code: u8 = if present { 1 } else { 0 }
    if present { if !alone { code = if piece { 2 } else { 0 } } }
    if card { code = 0; if cvv_piece { code = 2 } }
    code''', 'u8')
    constants(session, 'LOCAL_OVERHEAD')
    gate = method(session,'UnlockedVault.open_local')
    small = single(gate, 'if sealed.len() < 24').replace('sealed.len()','length').replace('fail .Malformed','return 0')
    short = single(gate, 'if sealed.len() < LOCAL_OVERHEAD').replace('sealed.len()','length').replace('fail .Decrypt','return 1')
    check('local_envelope','length: u64, verified: bool',small+'\n    '+short+'\n    if verified { 2 } else { 1 }','u8')


def ordered(source, clauses):
    at = 0
    for clause in clauses:
        at = source.index(clause,at) + len(clause)



def flow(name, blood, original, events):
    """Bind each observable stage to one fallible operation on either side.

    Compile the port as early returns, the original as a nested case tree.
    IDs label rejection sites. The two lists are sorted independently.
    """
    def sequence(text, column):
        result = []
        for code, event in enumerate(events, 1):
            needle = event[column]
            if text.count(needle) != 1:
                raise ValueError(f'{name} needs one occurrence of {needle}')
            result.append((text.index(needle), event[0], code))
        return sorted(result)

    post = 'ret == 0'
    for _, flag, code in reversed(sequence(original, 2)):
        post = f'if !{flag} {{ ret == {code} }} else {{ {post} }}'
    reference[name] = post
    lines = [f'if !{flag} {{ return {code} }}' for _,flag,code in sequence(blood, 1)]
    check(name, ', '.join(f'{v[0]}: bool' for v in events), '\n    '.join(lines+['0']), 'u8')


def admission():
    public = read('vault/public')
    session = read('vault/session')
    backup = read('actlog/backup')
    original = originals(root)
    def blood_fn(name):
        i=public.index('fn VaultPublic.'+name+'(')
        return public[i:public.index('\n}',i)]
    def rust_fn(name):
        vault=original['vault']
        i=vault.index('fn '+name+'(')
        return vault[i:vault.index('\n    }',i)]
    # Concatenation represents a call at its last fallible statement.
    flow('create', blood_fn('create_new') + blood_fn('wrapped_new'),
         rust_fn('create') + rust_fn('create_with'), [
        ('generated','Keys.random()?','Keys::random(rng)?'),
        ('wrapped','vault.vault3.wrap(keys.m(), group_public, k, mut wrapped)?','vault3::wrap(&keys.m, group_public, k, rng)?'),
    ])
    flow('decoy_create', method(session,'UnlockedVault.create_decoy'), rust_fn('create_decoy'), [
        ('knows','if !u.keys.knows_k()', 'self.keys.k.ok_or(Error::Malformed)?'),
        ('derived','u.decoy_keys()?', 'self.keys.decoy()?'),
        ('created','group_public)?', 'group_public, &k, rng)?'),
    ])
    flow('unlock', blood_fn('unlock_with'), rust_fn('unlock_with'), [
        ('decoded','v.wrapped()?', 'self.wrapped()?'),
        ('challenged','challenge_of(wrapped)?','vault3::challenge(&wrapped)?'),
        ('combined','combined(shares, r, partials)?','partials)?'),
        ('interpolated','interpolated(ks)?','pq_share::interpolate(ks)?'),
        ('unwrapped','unwrapped(wrapped, x_r, k, shares, mut m)?','vault3::unwrap(&wrapped, &x_r, &k, &shares.group_public)'),
        ('derived','keys_of(m, k)?','m.and_then(vault3::Keys::from_m)'),
        ('checked','?, v)?','keys?, self)'),
    ])
    flow('restore', blood_fn('restore_with'), rust_fn('restore_with'), [
        ('challenged','challenge_of(wrapped_m)?','vault3::challenge(wrapped_m).map_err'),
        ('first_partial','partial(a, r)?','partial_unlock(a, &r, rng)?'),
        ('second_partial','partial(b, r)?','partial_unlock(b, &r, rng)?'),
        ('combined','combined(a.public, r, partials)?','combine(&a.public, &r, &partials)?'),
        ('first_pq','put_k(a, mut ks[0..33])?', 'a.pq.ok_or(Error::OtherVault)?'),
        ('second_pq','put_k(b, mut ks[33..66])?', 'b.pq.ok_or(Error::OtherVault)?'),
        ('interpolated','interpolated(ks)?','pq_share::interpolate(&ks)?'),
        ('unwrapped','unwrapped(wrapped_m, x_r, k, a.public, mut m)?','vault3::unwrap(wrapped_m, &x_r, &k, &a.public.group_public)'),
        ('derived','keys_of(m, k)?','m.and_then(vault3::Keys::from_m)'),
    ])
    flow('backup_header',method(backup,'read_header'),original['backup'],[
        ('parsed','header_of(body) else { fail .Malformed }','serde_json::from_str(&body).map_err'),
        ('belongs','!theirs.same_keys(vault)','!header.vault.same_keys(vault)'),
        ('blobs','check_blobs(backup.blobs)?', 'check_blobs(&header.blobs)?'),
    ])
def finish():
    globals()[group]()
    proof = here / (group + '.proof')
    if proof.exists():
        (pkg/'proofs').mkdir()
        shutil.copyfile(proof, pkg/'proofs'/proof.name)
        names.extend(re.findall(r'^theorem vproof\.([^ ]+) :',proof.read_text(),re.M))
    Path(group+'.names').write_text('\n'.join(names)+'\n')
    (pkg/'body.blood').write_text('\n'.join(body)+'\n')
finish()
