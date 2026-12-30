#!/usr/bin/env python3
"""Shows the harness can fail: builds copies of blood/sshroot with one
deliberate fault each, outside the repo, and runs the tests that should catch
it. (Those of seal_kept and open_kept are harness/seal's.)

    python3 -I harness/sshroot/broken.py <scratch folder> [name...]

Runs at VR_PERCENT percent of the counts (4, unless given)."""
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
# name: file, what is there, what is put there, the test file
FAULTS = {
    'space-1681': ('ssh.blood', 'c == 0x1680', 'c == 0x1681', 'ssh'),
    'space-ascii': ('ssh.blood', '(c >= 9 && c <= 13)', '(c >= 9 && c <= 12)', 'ssh'),
    'hidden-to-180E': ('ssh.blood', '(0x180B, 0x180F)', '(0x180B, 0x180E)', 'ssh'),
    'name-in-bytes': ('ssh.blood', 'if n == 0 || n > max { return .None }', 'if n == 0 || bytes.len() > max { return .None }', 'ssh'),
    'letter-too-many-refused': ('ssh.blood', '    .Some(move out)\n}\n\n// --', '    if bits >= 6 { return .None }\n    .Some(move out)\n}\n\n// --', 'ssh'),
    'base64-tail': ('ssh.blood', 'if have > 1 { data[at + 1].to_u32() << 8 } else { 0 }', 'if have > 2 { data[at + 1].to_u32() << 8 } else { 0 }', 'ssh'),
    'printable-with-del': ('ssh.blood', 'if c < 32 || c >= 127 { return false }', 'if c < 32 || c >= 128 { return false }', 'ssh'),
    'named-key-one-off': ('ssh.blood', '(r.pos() - key.len(), key.len())', '(r.pos() - key.len() - 1, key.len())', 'ssh'),
    'agent-data-one-off': ('ssh.blood', 's.both.view_of()[s.key_len + 4..]', 's.both.view_of()[s.key_len + 3..]', 'ssh'),
    'agent-key-one-off': ('ssh.blood', 'data_end]), key_len }', 'data_end]), key_len: key_len + 1 }', 'ssh'),
    'flags-not-read': ('ssh.blood', 'r.u32_be().is_none() || !r.is_empty()', '!r.is_empty()', 'ssh'),
    'mpint-no-zero': ('ssh.blood', 'bytes[start] >= 0x80', 'bytes[start] > 0x80', 'ssh'),
    'key-not-checked': ('root.blood', 'message.check_ed25519(moved(public.group, t)?)?', 'let _ = moved(public.group, t)?', 'signing'),
    'with-itself-later': ('root.blood', '    if asker == share.id { fail .BadDeviceId }', '    if asker == share.id { fail .SignFailed }', 'signing'),
    'tweak-length': ('root.blood', '    n[3] = 16', '    n[3] = 15', 'signing'),
    'nonces-of-another': ('root.blood', '!std.bytes.eq(made_for, key_id) || !commitments', '!commitments', 'signing'),
    'member-not-checked': ('root.blood', 'for m in cosigners { insert(mut others, Held { id: m.id, point: ed_public(m.point)? }) }', 'for m in cosigners { insert(mut others, Held { id: m.id, point: group }) }', 'signing'),
    'commitments-after-all': ('root.blood', 'if commitments_hold(signers) { e } else { .SignFailed }', 'e', 'signing'),
    'share-not-moved': ('root.blood', 'scalar.add(s, t.t)', 'scalar.add(s, s)', 'signing'),
}


def main():
    scratch = os.path.abspath(sys.argv[1])
    assert not scratch.startswith(REPO + os.sep), 'a scratch folder outside the repo'
    names = sys.argv[2:] or list(FAULTS)
    env = dict(os.environ, VR_PERCENT=os.environ.get('VR_PERCENT', '4'), CARGO_TARGET_DIR=os.path.join(scratch, 'target'))
    print('| Fault | Caught by (mismatches / comparisons) |\n|---|---|', flush=True)
    for name in names:
        file, old, new, tests = FAULTS[name]
        pkg, lib = os.path.join(scratch, name, 'pkg'), os.path.join(scratch, name, 'lib')
        shutil.rmtree(os.path.join(scratch, name), ignore_errors=True)
        shutil.copytree(os.path.join(REPO, 'blood/sshroot'), pkg, ignore=shutil.ignore_patterns('.blood'))
        path = os.path.join(pkg, file)
        text = open(path).read()
        assert text.count(old) == 1, f'{name}: {text.count(old)} places'
        open(path, 'w').write(text.replace(old, new))
        built = subprocess.run([os.path.join(HERE, 'build-blood.sh')], env=dict(env, VR_PKG=pkg, VR_OUT=lib), capture_output=True, text=True)
        assert built.returncode == 0, f'{name}: {built.stdout}{built.stderr}'
        run = subprocess.run(
            ['cargo', 'test', '--offline', '--release', '--no-fail-fast', '--test', tests, '--', '--nocapture', '--test-threads', '1'],
            cwd=HERE, env=dict(env, VR_BLOOD_LIB_DIR=lib), capture_output=True, text=True)
        found = re.findall(r'(\w+): .*?compared=(\d+) mismatches=(\d+)', run.stdout)
        assert found, run.stdout[-500:] + run.stderr[-500:]
        caught = [f'{t} {m} / {c}' for t, c, m in found if m != '0']
        print(f"| {name} | {', '.join(caught) or '**NOT CAUGHT**'} |", flush=True)


main()
