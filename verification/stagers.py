"""Run every proof bundle's stager against this tree, and the transport audit. Fail if one stops.

A stager reads the sources its proof is about and stops when a pinned file or a line it cuts has
changed. check-evidence.py compares hashes of files; this says whether each proof is still a proof
of the present source. No prover runs: about a minute. It also tries two broken copies that the
decoy-guards stager must refuse.

    python3 -B verification/stagers.py            from the repository's root

Inputs from outside the repository are checked first (`--inputs` lists them and how to get each).
A bundle whose input is not here is not run and is reported as NO INPUT; that is not a stop.

Exit 0: every stager ran and none stopped. Exit 1: a stager stopped on the source: a proof is no
longer of this tree, and someone has to look. Exit 3: nothing stopped, but some bundles were not
run for want of an input.

Not run here: the der and tls bundles, which are staged inside upstream's own package by cic/run.sh.
"""
from pathlib import Path
import os, shutil, subprocess, sys, tempfile

here = Path(__file__).resolve().parent
top = Path(os.environ.get('VULTI_ROOT', here.parent)).resolve()
cic = here / 'cic'

# How each stager is called, as its own run.sh calls it.
GROUPS = {   # stage.py <root> <group>, in an empty working folder
    'backup_port': 'merge validate files search', 'decoy_port': 'selection restore mirror predicates',
    'decoy_state': 'exchange held', 'key_port': 'frames recover', 'slot_port': 'history faults authority fields',
    'store_port': 'read init layout filler', 'vault_port': 'phrase space seal opening',
    'vaultlife': 'formation combining restore credentials rotation records admission',
}
PARTS = {    # stage.py <root> <folder> <part>
    'decompose': 'zero middle wrap', 'make_hint': 'over under inside edge_zero edge_set',
    'state': 'backup keytags policy projected wide', 'derp': 'host_byte token_byte',
}
PREMADE = {'handshake', 'history', 'packet', 'pair_port', 'quic_wire', 'tls_wire'}   # run.sh makes apps/vproof first


RUST = '3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8'
RUST_OLD = '11be36880d641294fcc551c5f0a9710c4d901ddf'
TLS = 'f3fc22cb0beab5bef698feaf274a7d472deb61af'
PROVER = 'fe71aaefeb53982af2dd4b32ceaf81782250203c'
CRATES = ['chacha20-0.9.1', 'libcrux-ml-dsa-0.0.12', 'libcrux-ml-kem-0.0.12']
GO = 'github.com/tailscale/wireguard-go@v0.0.0-20261117232807-a1800e9c5305'


def has_commit(env, rev):
    repo = os.environ.get(env)
    return bool(repo) and subprocess.run(['git', '-C', repo, 'cat-file', '-e', rev + '^{commit}'], capture_output=True).returncode == 0


def crate(name):
    cache = Path(os.environ.get('CARGO_HOME', Path.home() / '.cargo')) / 'registry/cache'
    return any(cache.glob(f'*/{name}.crate'))


def inputs():
    """name -> (present, how to get it). Nothing here is fetched by this script."""
    go = Path(os.environ.get('GOMODCACHE', Path.home() / 'go/pkg/mod')) / GO
    relay = os.environ.get('IROH_RELAY_CRATE')
    found = {
        'rust': (has_commit('VULTI_RUST', RUST), f'VULTI_RUST=<clone of github.com/vultisig/vulti that holds {RUST[:8]}>'),
        'rust-old': (has_commit('VULTI_RUST', RUST_OLD), f'the same clone, with {RUST_OLD[:8]} too (git fetch origin {RUST_OLD})'),
        'blood': (has_commit('BLOOD_SRC', TLS) and has_commit('BLOOD_SRC', PROVER),
                  f'BLOOD_SRC=<clone of github.com/anomalyco/blood that holds {TLS[:8]} and {PROVER[:8]} (branch feat/formal-verify)>'),
        'relay': (bool(relay and Path(relay).is_file()) or crate('iroh-relay-1.7.0'),
                  'IROH_RELAY_CRATE=<iroh-relay-1.7.0.crate> from https://static.crates.io/crates/iroh-relay/iroh-relay-1.7.0.crate (SHA-256 36c60940…62aa, checked by the stager)'),
        'go': (go.is_dir(), f'go mod download {GO.split("@")[0]}@a1800e9c5305   (into Go\'s module cache)'),
    }
    for name in CRATES:
        found[name] = (crate(name), f'cargo fetch --locked in harness-mldsa, harness-mlkem and harness-xchacha puts {name}.crate into Cargo\'s cache')
    return found


MARKS = {'VULTI_RUST': ['rust'], 'BLOOD_SRC': ['blood'], 'IROH_RELAY_CRATE': ['relay'], 'wireguard-go': ['go'], RUST_OLD[:8]: ['rust-old'],
         'chacha20-0.9.1': ['chacha20-0.9.1'], 'libcrux-ml-dsa': ['libcrux-ml-dsa-0.0.12'], 'libcrux-ml-kem': ['libcrux-ml-kem-0.0.12']}


def needs(script, seen=None):
    """The inputs a stager names, with those of the stagers and helpers it calls."""
    seen = seen if seen is not None else set()
    if script in seen or not script.is_file(): return set()
    seen.add(script)
    text = script.read_text()
    out = {i for mark, names in MARKS.items() if mark in text for i in names}
    import re
    for other in re.findall(r"['\"/]([a-z_0-9]+)/(stage|upstream|reference|audit|generate)\.py", text):
        out |= needs(cic / other[0] / (other[1] + '.py'), seen)
    for module in re.findall(r'^(?:import|from) ([a-z_0-9]+)', text, re.M):   # helpers beside it, or in reference/
        for place in (script.parent, here / 'reference'):
            out |= needs(place / (module + '.py'), seen)
    for helper in ('upstream.py', 'reference.py', 'audit.py', 'generate.py'):
        if helper[:-3] in text: out |= needs(script.parent / helper, seen)
    return out


def run(label, args, cwd):
    done = subprocess.run([sys.executable, '-B', *map(str, args)], cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if done.returncode:
        lines = done.stdout.strip().splitlines()
        return f'{label}: {lines[-1][:200] if lines else "stopped"}'


def main():
    stopped, count, lacking = [], 0, []
    have = inputs()
    missing = {name for name, (ok, _) in have.items() if not ok}
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        def folder(name, made=False):
            d = tmp / name
            d.mkdir(parents=True)
            if made:
                (d / 'apps/vproof/specs').mkdir(parents=True)
                (d / 'apps/vproof/proofs').mkdir()
            return d
        known = set()
        for stage in sorted(cic.glob('*/stage.py')):
            name = stage.parent.name
            known.add(name)
            if name in GROUPS:
                jobs = [(f'{name}/{g}', [stage, top, g], folder(f'{name}-{g}')) for g in GROUPS[name].split()]
            elif name in PARTS:
                jobs = []
                for part in PARTS[name].split():
                    d = folder(f'{name}-{part}')
                    jobs.append((f'{name}/{part}', [stage, top, d / 'out', part], d))
            else:
                d = folder(name)
                out = folder(f'{name}-out', made=True) if name in PREMADE else d / 'out'
                jobs = [(name, [stage, top, out], d)]
            want = needs(stage) & missing
            if want:
                lacking.append(f'{name}: {", ".join(sorted(want))}')
                continue
            for label, args, cwd in jobs:
                count += 1
                why = run(label, args, cwd)
                if why: stopped.append(why)
        for name in sorted(set(GROUPS) | set(PARTS) | PREMADE):
            if name not in known: stopped.append(f'{name}: listed here, but it has no stager any more')
        for script in ('stage.py', 'extra.py'):       # the bundles vulti, extra, no_room and sealed_len
            d = folder('top-' + script)
            (d / 'out/apps/vproof/specs').mkdir(parents=True)
            count += 1
            why = run('cic/' + script, [cic / script, top, d / 'out'], d)
            if why: stopped.append(why)
        if 'blood' in missing: lacking.append('reference/transport/audit.py: blood')
        else:
          count += 1
          why = run('reference/transport/audit.py', [here / 'reference/transport/audit.py'], top)
          if why: stopped.append(why)

        # Two copies the decoy-guards stager must refuse (ruling of 30 December on Stored.set_main).
        core = top / 'blood/ui_app/core'
        marker = "    if app.device.Disk.read(app.places.UNOPENED).is_some() { app.device.Disk.remove(app.places.UNOPENED) }\n"
        note = "    // Before anything asks which of the two was opened.\n"
        guard = "    if s.decoy { return }\n"
        source = (core / 'stored.blood').read_text()
        if note + marker + guard not in source:
            stopped.append('isolation: Stored.set_main no longer has the ruled statement before its guard')
        else:
            for label, text in (('the statement behind the guard', source.replace(note + marker + guard, guard + note + marker)),
                                ('a statement that reads the session before the guard', source.replace(note + marker + guard, note + marker + "    let _ = s.decoy_slot\n" + guard))):
                copy = folder('broken-' + label.replace(' ', '-'))
                shutil.copytree(core, copy / 'blood/ui_app/core')
                (copy / 'blood/ui_app/core/stored.blood').write_text(text)
                count += 1
                if not run(label, [cic / 'isolation/stage.py', copy, copy / 'out'], copy):
                    stopped.append(f'isolation: the stager accepts {label}')
    for why in stopped: print('STOPPED', why)
    for why in lacking: print('NO INPUT', why)
    for name in sorted(missing): print(f'MISSING {name}: {have[name][1]}')
    print(f'{count} stager runs, {len(stopped)} stopped on the source, {len(lacking)} bundles not run for want of an input')
    return 1 if stopped else 3 if lacking else 0


if __name__ == '__main__':
    if sys.argv[1:] == ['--inputs']:
        for name, (ok, how) in inputs().items(): print('here   ' if ok else 'MISSING', name + ':', how)
        sys.exit(0)
    sys.exit(main())
