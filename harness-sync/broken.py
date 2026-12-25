#!/usr/bin/env python3
"""Shows the harness can fail: builds copies of blood/sync with one deliberate
fault each, outside the repo, and runs the test that should catch it.

    python3 -I harness-sync/broken.py <scratch folder> [name...]

Runs the tests at 5% of their counts (VY_PERCENT), four copies at a time
(VY_JOBS). The tests are linked with each copy's library, so nothing of one
copy is in another. Prints a table; a copy nobody catches is said so, and the
exit status is then 1."""
import os
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
# name: file, what is there, what is put there, the test
FAULTS = {
    'search-stops-short': ('log.blood', '!= .Greater { base = base + half }', '== .Less { base = base + half }', 'applying'),
    'batch-count-little-endian': ('log.blood', '    m.push_u32_be(ids.len().to_u32())\n', '    m.push_u32_le(ids.len().to_u32())\n', 'applying'),
    'ecdsa-not-checked': ('log.blood', '.verify(key, message.view_of(), sig)? } catch { _ => false }) {', '.verify(key, message.view_of(), sig)? || true } catch { _ => false }) {', 'applying'),
    'mldsa-not-checked': ('log.blood', '    try { k.verify_in(sync.vault.vault3.RETIRE_CONTEXT, message.view_of(), pq)? } catch { _ => { fail .BadRetirement } }\n', '', 'applying'),
    'bad-der-a-bad-retirement': ('log.blood', 'sig_of_der(der, mut sig)? } catch { _ => { fail MALFORMED } }', 'sig_of_der(der, mut sig)? } catch { _ => { fail .BadRetirement } }', 'applying'),
    'batch-id-not-checked': ('log.blood', '                if batch_id(m) != b { fail .BadRetirement }\n', '', 'applying'),
    'batches-always-written': ('log.blood', '    if !m.is_empty() {\n        out.push_str(",\\"batches\\":")', '    if true {\n        out.push_str(",\\"batches\\":")', 'json_read_and_written'),
    'null-batches-taken': ('log.blood', '    if !n.is_map() { return .None }\n    let it = n.members()\n', '    if n.is_null() { return .Some(out) }\n    if !n.is_map() { return .None }\n    let it = n.members()\n', 'json_read_and_written'),
    'split-by-record-only': ('log.blood', '        if o == .Equal { std.text.cmp(a.0, b.0) } else { o }', '        std.text.cmp(a.0, b.0)', 'split'),
    'split-big-counts': ('log.blood', 'let big = if FRAME + takes > max { takes } else { 0 }', 'let big: u64 = 0', 'split'),
    'split-one-byte-more': ('log.blood', '- at.big > max && at.size > FRAME', '- at.big > max + 1 && at.size > FRAME', 'split'),
    'split-frame': ('log.blood', 'const FRAME: u64 = 64', 'const FRAME: u64 = 65', 'split'),
    'added-though-retired': ('log.blood', '    if log.retired.contains(id) { return false }\n', '', 'mending'),
    'delta-sends-retired': ('log.blood', '{ id => theirs.records.contains(id) || theirs.retired.contains(id) }', '{ id => theirs.records.contains(id) }', 'summaries_and_sketches'),
    'delta-all-batches': ('log.blood', 'if named.contains(b) { d.batches.insert', 'if true { d.batches.insert', 'summaries_and_sketches'),
    'apply-changes-first': ('log.blood', '    if bad is .Some(e) { fail e }\n    let blobs', '    delta.batches.for_each { b, batch => log.batches.insert(b.clone(), batch.clone()) }\n    if bad is .Some(e) { fail e }\n    let blobs', 'applying'),
    'apply-huge-wins': ('log.blood', 'if theirs > BATCH_IDS && mine <= BATCH_IDS {', 'if false {', 'applying'),
    'apply-huge-from-1024': ('log.blood', 'if theirs > BATCH_IDS && mine', 'if theirs >= BATCH_IDS && mine', 'applying'),
    'apply-tie-other-way': ('log.blood', 'std.text.cmp(now, b) == .Less)', 'std.text.cmp(now, b) == .Greater)', 'applying'),
    'apply-takes-their-batch': ('log.blood', '        if !held { log.retired.insert(id.clone(), value.clone()) }', '        log.retired.insert(id.clone(), value.clone())', 'applying'),
    'apply-counts-known': ('log.blood', '        if log.records.contains(id) || log.retired.contains(id) { continue }', '        if log.retired.contains(id) { continue }', 'applying'),
    'apply-keeps-unnamed': ('log.blood', '    if !delta.batches.is_empty() { log.drop_unnamed_batches() }\n', '', 'applying'),
    'apply-drops-always': ('log.blood', '    if !delta.batches.is_empty() { log.drop_unnamed_batches() }\n', '    log.drop_unnamed_batches()\n', 'applying'),
    'mend-every-time': ('log.blood', '    if log.mended { return }\n', '', 'mending'),
    'mend-not-refiled': ('log.blood', '            if unhex(blob) is .Some(b) { let _ = log.add(b) }\n', '', 'mending'),
    'mend-keeps-records': ('log.blood', '    for id in proven { let _ = log.records.remove(id) }\n', '', 'mending'),
    'mend-id-not-checked': ('log.blood', 'let holds = batch_id(m) == b && ', 'let holds = ', 'mending'),
    'mend-list-not-checked': ('log.blood', '                if lists(batch.ids, id) {', '                if true {', 'mending'),
    'pack-takes-capitals': ('packed.blood', '    for i in 0..6u64 { t[97 + i] = (10 + i).to_u8() }', '    for i in 0..6u64 { t[97 + i] = (10 + i).to_u8(); t[65 + i] = (10 + i).to_u8() }', 'packed'),
    'pack-no-prefix-needed': ('packed.blood', '.Some(b) => put_id(mut out, b), .None => false }', '.Some(b) => put_id(mut out, b), .None => put_id(mut out, value) }', 'packed'),
    'unpack-more-after': ('packed.blood', 'if p.is_at_end() { .Some(d) }', 'if true { .Some(d) }', 'packed'),
    'sketch-tag': ('sketch.blood', "const GONE: u8 = 't'", "const GONE: u8 = 'r'", 'summaries_and_sketches'),
    'sketch-padding-taken': ('sketch.blood', '    if at % 8 != 0 && data[at / 8].to_u64()', '    if false && data[at / 8].to_u64()', 'summaries_and_sketches'),
    'sketch-out-of-range': ('sketch.blood', '        if h >= range { return .None }\n', '', 'summaries_and_sketches'),
    'sketch-equal-dropped': ('sketch.blood', '    hashes.sort()\n', '    hashes.sort()\n    hashes.dedup()\n', 'summaries_and_sketches'),
    'fingerprint-without-tags': ('sketch.blood', '        h.update(gone)\n', '        h.update(held)\n', 'summaries_and_sketches'),
}


def one(scratch, env, name):
    file, old, new, test = FAULTS[name]
    pkg, lib = os.path.join(scratch, name, 'pkg'), os.path.join(scratch, name, 'lib')
    shutil.rmtree(os.path.join(scratch, name), ignore_errors=True)
    shutil.copytree(os.path.join(REPO, 'blood/sync'), pkg, ignore=shutil.ignore_patterns('.blood'))
    path = os.path.join(pkg, file)
    text = open(path).read()
    if text.count(old) != 1:
        return name, test, f'NOT MADE: the text is there {text.count(old)} times', False
    open(path, 'w').write(text.replace(old, new))
    built = subprocess.run([os.path.join(HERE, 'build-blood.sh')], env=dict(env, VY_PKG=pkg, VY_OUT=lib), capture_output=True, text=True)
    if built.returncode:
        return name, test, 'NOT BUILT: ' + (built.stdout + built.stderr)[-400:], False
    target = os.path.join(scratch, f'target-{env["SLOT"]}')
    run = subprocess.run(['cargo', 'test', '--offline', '--profile', 'diff', '--tests', test, '--', '--nocapture'],
                         cwd=HERE, env=dict(env, VY_BLOOD_LIB_DIR=lib, CARGO_TARGET_DIR=target), capture_output=True, text=True)
    shutil.rmtree(os.path.join(scratch, name))
    found = re.search(rf'^{test}: .*compared=(\d+) mismatches=(\d+)', run.stdout, re.M)
    if not found:
        return name, test, 'NO RESULT: ' + run.stderr[-300:], False
    caught = int(found[2]) > 0
    return name, test, f'{found[2]} / {found[1]}' + ('' if caught else ' **NOT CAUGHT**'), caught


def main():
    scratch = os.path.abspath(sys.argv[1])
    assert not scratch.startswith(REPO + os.sep), 'a scratch folder outside the repo'
    names = sys.argv[2:] or list(FAULTS)
    jobs = int(os.environ.get('VY_JOBS', '4'))
    env = dict(os.environ, VY_PERCENT=os.environ.get('VY_PERCENT', '5'), VY_THREADS='1', CARGO_BUILD_JOBS='2')

    # Each lane starts from what run-tests.py built, not from nothing.
    for k in range(jobs):
        to = os.path.join(scratch, f'target-{k}')
        if not os.path.exists(to):
            subprocess.run(['cp', '-a', os.path.join(REPO, 'target/m-sync'), to], check=True)

    def lane(k):
        out = []
        for n in names[k::jobs]:
            out.append(one(scratch, dict(env, SLOT=str(k)), n))
            print(f'{n}: {out[-1][2]}', file=sys.stderr, flush=True)
        return out

    print('| Fault | Test | Mismatches / comparisons |\n|---|---|---|', flush=True)
    with ThreadPoolExecutor(jobs) as pool:
        found = {r[0]: r for lane_ in pool.map(lane, range(jobs)) for r in lane_}
    for n in names:
        print(f'| {n} | {found[n][1]} | {found[n][2]} |')
    missed = [n for n in names if not found[n][3]]
    print(f'{len(names) - len(missed)} of {len(names)} caught', *missed)
    sys.exit(bool(missed))


main()
