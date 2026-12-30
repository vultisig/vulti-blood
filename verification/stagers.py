"""Run every proof bundle's stager against this tree, and the transport audit. Fail if one stops.

A stager reads the sources its proof is about and stops when a pinned file or a line it cuts has
changed. check-evidence.py compares hashes of files; this says whether each proof is still a proof
of the present source. No prover runs: about a minute. It also tries two broken copies that the
decoy-guards stager must refuse.

    python3 -B verification/stagers.py            from the repository's root

Needs, from the environment (env.sh says what each is): VULTI_RUST, BLOOD_SRC, Cargo's cache with
the locked crates, IROH_RELAY_CRATE or that crate in Cargo's cache, and the wireguard-go module in
Go's cache (cic/tailcat_port). A stager that cannot find one of these stops, and so does this.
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


def run(label, args, cwd):
    done = subprocess.run([sys.executable, '-B', *map(str, args)], cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if done.returncode:
        lines = done.stdout.strip().splitlines()
        return f'{label}: {lines[-1][:200] if lines else "stopped"}'


def main():
    stopped, count = [], 0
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
    print(f'{count} stager runs, {len(stopped)} stopped')
    return 1 if stopped else 0


if __name__ == '__main__':
    sys.exit(main())
