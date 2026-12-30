#!/usr/bin/env python3
"""Shows the harness can fail: builds copies of blood/vault with one deliberate
fault each, outside the repo, and runs the test that should catch it.

    python3 -I harness/vault/broken.py <scratch folder> [name...]

Needs blood on the PATH's usual place and the crates fetched. Runs at 5% of the
counts (VV_PERCENT). Prints a table; a copy nobody catches is said so."""
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
# name: file, what is there, what is put there, the test file and test
FAULTS = {
    'label-one-longer': ('labels.blood', 'if n > LABEL_MAX { return .None }', 'if n > LABEL_MAX + 1 { return .None }', 'pure', 'sites_notes_and_labels'),
    'menu-last-of-a-case': ('labels.blood', '{ std.text.cmp(a.key, b.key) }', '{ if a.key == b.key { b.at.cmp(a.at) } else { std.text.cmp(a.key, b.key) } }', 'pure', 'sites_notes_and_labels'),
    'note-line-not-trimmed': ('labels.blood', 'if vault.text.trim(last) == l {', 'if last == l {', 'pure', 'sites_notes_and_labels'),
    'history-one-more': ('labels.blood', 'if e.password_history.len() == PASSWORD_HISTORY ||', 'if e.password_history.len() == PASSWORD_HISTORY + 1 ||', 'pure', 'entries_alone'),
    'history-keeps-own': ('labels.blood', '|| password == e.password { return }', '{ return }', 'pure', 'entries_alone'),
    'zeroize-leaves-host': ('labels.blood', '    std.text.zeroize(mut e.host)\n', '', 'pure', 'entries_alone'),
    'null-recent-taken': ('credential.blood', 'if m[5] is .Some(v) { c.recent', 'if given(m[5]) is .Some(v) { c.recent', 'pure', 'json_read_and_written'),
    'entry-key-as-given': ('public.blood', '    try { v.entry()?.same(key) } catch { _ => false }', '    let _ = try { v.entry()?.show()[0] } catch { _ => { return false } }\n    let b: [u8; 1233] = [0; 1233]\n    key.to_bytes(mut b)\n    std.enc.hex_str(b) == v.entry3', 'vaults', 'create_and_decoys'),
    'retire-pq-not-checked': ('public.blood', '        std.bytes.eq(p.bytes, parts.retire_pq.bytes)', '        p.bytes.len() == parts.retire_pq.bytes.len()', 'vaults', 'create_and_decoys'),
    'decoy-forgets-k': ('vault3.blood', '        d.has_k = true\n', '', 'vaults', 'create_and_decoys'),
    'k-before-partials': ('public.blood', '    let x_r = combined(shares, r, partials)?\n    let k = interpolated(ks)?\n    defer std.mem.volatile_zero(mut k)\n', '    let k = interpolated(ks)?\n    defer std.mem.volatile_zero(mut k)\n    let x_r = combined(shares, r, partials)?\n', 'vaults', 'unlock'),
    'unlock-not-checked': ('public.blood', 'UnlockedVault.checked(keys_of(m, k)?, v)?', 'UnlockedVault.from_keys(keys_of(m, k)?)', 'vaults', 'unlock'),
    'restore-says-malformed': ('public.blood', 'let r = try { challenge_of(wrapped_m)? } catch { _ => { fail .OtherVault } }', 'let r = challenge_of(wrapped_m)?', 'vaults', 'restore'),
    'restore-k-first': ('public.blood', 'let .Some(k) = share.pq_scalar() else { fail .OtherVault }', 'let .Some(k) = share.pq_scalar() else { fail .Malformed }', 'vaults', 'restore'),
    'no-tag-left-out': ('session.blood', '        json.push_str("null")', '        json.push_str("\\"\\"")', 'session', 'records'),
    'bad-tag-a-proposal': ('session.blood', '    if record.auth is .Some(tag) { u.verify(record.body, tag)? }', '    if record.auth is .Some(tag) { try { u.verify(record.body, tag)? } catch { _ => { authenticated = false } } }', 'session', 'records'),
    'short-tag-malformed': ('session.blood', '    if !same { fail .Decrypt }', '    if !same { if given.len() != 32 { fail .Malformed }; fail .Decrypt }', 'session', 'records'),
    'piece-written': ('session.blood', '    if e.totp is .Some(t) { if t.piece != 0 { fail .BadOtpauth } }\n', '', 'session', 'records'),
    'marker-keeps-page': ('session.blood', '        wipe_text(mut e.login_url)\n', '', 'session', 'records'),
    'marker-keeps-history': ('session.blood', '        e.wipe_history()\n        wipe_text', '        wipe_text', 'session', 'records'),
    'stamped-by-proposals': ('session.blood', 'if !u.kept[i].authenticated || u.kept[i].entry.id != id { continue }', 'if u.kept[i].entry.id != id { continue }', 'session', 'saves_after_reading'),
    'stamped-by-the-oldest': ('session.blood', 'u.kept[i].entry.updated_at >= u.kept[b]', 'u.kept[i].entry.updated_at <= u.kept[b]', 'session', 'saves_after_reading'),
    'forgets-only-when-all-go': ('session.blood', '    if staying == u.kept.len() { return }', '    if staying > 0 { return }', 'session', 'saves_after_reading'),
    'never-forgets': ('session.blood', 'if live.get_cloned(id).is_some() { keep[i]', 'if true { keep[i]', 'session', 'saves_after_reading'),
    'forgets-another': ('session.blood', '        if i != n { u.kept.swap(n, i) }\n', '', 'session', 'saves_after_reading'),
    'places-not-moved': ('session.blood', 'stay.insert(id.clone(), place[i])', 'stay.insert(id.clone(), i)', 'session', 'saves_after_reading'),
    'cache-not-used': ('session.blood', '    if u.opened.get_cloned(id) is .Some(i) { return (u.kept[i].entry.twin(), u.kept[i].authenticated) }\n', '', 'session', 'saves_after_reading'),
    'alone-is-split': ('session.blood', '            if !t.alone {\n', '            if true {\n', 'session', 'pieces_of_codes'),
    'pin-stays': ('session.blood', 'twin_without("cvv", "pin")', 'twin_without("cvv", "PIN")', 'session', 'pieces_of_codes'),
    'cosigner-keeps-issuer': ('session.blood', 'u.piece(t, id, false)', 'u.piece(t, id, true)', 'session', 'pieces_of_codes'),
    'cosigner-16': ('session.blood', 'id >= 6 && id <= 15', 'id >= 6 && id <= 16', 'session', 'pieces_of_codes'),
    'local-label': ('session.blood', 'b"vulti/local/v1/"', 'b"vulti/local/v1"', 'session', 'this_disk_and_proofs'),
    'local-short-malformed': ('session.blood', 'if sealed.len() < LOCAL_OVERHEAD { fail .Decrypt }', 'if sealed.len() < LOCAL_OVERHEAD { fail .Malformed }', 'session', 'this_disk_and_proofs'),
    'proof-prefix': ('session.blood', 'std.crypto.ct_eq(u.cosign_proof(request), proof)', 'proof.len() <= 32 && std.crypto.ct_eq(u.cosign_proof(request)[0..proof.len()], proof)', 'session', 'this_disk_and_proofs'),
    'retire-context': ('vault3.blood', 'b"vulti/retire/v3"', 'b"vulti/retire/v2"', 'session', 'retirements'),
    'seal3-point-malformed': ('upstream.blood', '        .BadPoint => .BadPoint,\n        .Malformed => .Malformed,\n        .Decrypt => .Decrypt,\n        .Room', '        .BadPoint => .Malformed,\n        .Malformed => .Malformed,\n        .Decrypt => .Decrypt,\n        .Room', 'session', 'records'),
    'vault3-wrap-label': ('vault3.blood', 'const WRAP: [u8] = b"vulti/vault-key/v3"', 'const WRAP: [u8] = b"vulti/vault-key/v2"', 'vaults', 'unlock'),
    'menu-repeat-by-slot': ('labels.blood', 'if before > 0 && in_use[before - 1] == in_use[i] { continue }', 'if before > 0 && in_use[before - 1].len() == in_use[i].len() { continue }', 'pure', 'sites_notes_and_labels'),
    'unlock-first-equation': ('unlock_p384.blood', 'if !(ok1 && ok2)', 'if !ok1', 'vaults', 'unlock'),
    'unlock-second-equation': ('unlock_p384.blood', 'if !(ok1 && ok2)', 'if !ok2', 'vaults', 'unlock'),
    'unlock-of-any-epoch': ('unlock_p384.blood', '        if p.epoch != public.epoch { fail .EpochMismatch }\n', '', 'vaults', 'unlock'),
    'menu-order-by-head': ('labels.blood', 'a.head.cmp(b.head) } else { std.text.cmp(a.key, b.key) }', 'a.head.cmp(b.head) } else { std.Ordering.Equal }', 'pure', 'sites_notes_and_labels'),
    'seal3-label': ('seal3.blood', 'b"vulti/seal/v3"', 'b"vulti/seal/v2"', 'session', 'records'),
    'authored-without-tag': ('session.blood', '        let .Some(tag) = record.auth else { fail .Decrypt }\n        u.verify(record.body, tag)?\n', '        if record.auth is .Some(tag) { u.verify(record.body, tag)? }\n', 'session', 'authored'),
}


def main():
    scratch = os.path.abspath(sys.argv[1])
    assert not scratch.startswith(REPO + os.sep), 'a scratch folder outside the repo'
    names = sys.argv[2:] or list(FAULTS)
    env = dict(os.environ, VV_PERCENT=os.environ.get('VV_PERCENT', '5'), CARGO_TARGET_DIR=os.path.join(scratch, 'target'))
    print('| Fault | Test | Mismatches / comparisons |\n|---|---|---|', flush=True)
    for name in names:
        file, old, new, tests, test = FAULTS[name]
        pkg, lib = os.path.join(scratch, name, 'pkg'), os.path.join(scratch, name, 'lib')
        shutil.rmtree(os.path.join(scratch, name), ignore_errors=True)
        shutil.copytree(os.path.join(REPO, 'blood/vault'), pkg, ignore=shutil.ignore_patterns('.blood'))
        path = os.path.join(pkg, file)
        text = open(path).read()
        assert text.count(old) == 1, f'{name}: {text.count(old)} places'
        open(path, 'w').write(text.replace(old, new))
        built = subprocess.run([os.path.join(HERE, 'build-blood.sh')], env=dict(env, VV_PKG=pkg, VV_OUT=lib), capture_output=True, text=True)
        assert built.returncode == 0, f'{name}: {built.stdout}{built.stderr}'
        run = subprocess.run(
            ['cargo', 'test', '--offline', '--profile', 'diff', '--test', tests, test, '--', '--nocapture'],
            cwd=HERE, env=dict(env, VV_BLOOD_LIB_DIR=lib), capture_output=True, text=True)
        found = re.search(r'compared=(\d+) mismatches=(\d+)', run.stdout)
        what = f'{found[2]} / {found[1]}' if found else run.stderr[-300:]
        if found and int(found[2]) == 0:
            what += ' **NOT CAUGHT**'
        print(f'| {name} | {test} | {what} |', flush=True)


main()
