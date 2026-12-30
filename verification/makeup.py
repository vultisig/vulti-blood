"""What the headline counts are made of, computed from the stored logs and targets.txt.
`makeup.py --write` puts it between the markers in README.md; check-evidence.py requires it to be current."""
from collections import Counter
from pathlib import Path
import re, sys
from inventory import targets, labels
here = Path(__file__).resolve().parent
BEGIN, END = '<!-- makeup:begin (written by makeup.py) -->', '<!-- makeup:end -->'
plural = dict(I='functions cut from the shipped source at staging time', P='projections (a copy that keeps selected inputs or branches, written or assembled for the proof)',
              R='reference targets (the original\'s behaviour, transcribed)', M='models', S='standard library functions')

def text():
    kinds = targets()
    rows = []
    theorems = 0
    logs = sorted(c.with_suffix('.log') for c in (here/'cic').rglob('*.bproof'))
    for log in logs:
        body = log.read_text()
        theorems += len(set(re.findall(r'^THEOREM (\S+): steps=', body, re.M)))
        for name, goals in re.findall(r'^PROVED (\S+) \[pCIC total\]: goals=(\d+)/', body, re.M):
            rows.append((int(goals), log.parent.name if log.parent.name != 'evidence' else log.stem, name.removeprefix('vproof.'),
                         kinds[(log.stem, name.removeprefix('vproof.'))][1]))
    total = sum(r[0] for r in rows)
    by = Counter(); goals = Counter()
    for g, _, _, k in rows:
        by[k] += 1; goals[k] += g
    top = sorted(rows, reverse=True)[:4]
    share = sum(r[0] for r in top)
    out = [BEGIN,
        f'**What the counts are.** {total:,} path obligations in {len(rows)} contract checks and {len(logs)} bundles, and {theorems} derived theorems. '
        'An obligation is one branch path of one function; the count grows with the number of branches, not with what is shown. '
        f'The four largest contracts, {", ".join(f"`{n}` ({g:,})" for g, _, n, _ in top)}, are {share:,} of them ({100*share//total}%).',
        '',
        '| The contract is about | Contracts | Obligations |', '| --- | ---: | ---: |']
    for k in 'IPRMS':
        out.append(f'| {plural[k]} | {by[k]} | {goals[k]:,} |')
    out += ['', 'A contract is as strong as its precondition and postcondition: the prover does not check that a precondition can hold. '
            'Each bundle\'s README says what it assumes.', END]
    return '\n'.join(out)

def current(readme):
    s = readme.read_text()
    return s[s.index(BEGIN):s.index(END)+len(END)] if BEGIN in s and END in s else None

if __name__ == '__main__':
    readme = here/'README.md'
    if sys.argv[1:] == ['--write']:
        s = readme.read_text()
        old = current(readme)
        readme.write_text(s.replace(old, text()) if old else s)
        if not old: sys.exit('No markers in README.md')
    else:
        print(text())
