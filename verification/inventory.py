"""Audit the coverage map against every proved contract, including new packages."""
from collections import Counter, defaultdict
from pathlib import Path
import json
import re
import sys
import tomllib

here = Path(__file__).resolve().parent
root = here.parent
labels = dict(I="function", P="projection", M="model", R="reference", S="stdlib")


def targets():
    assignments = {}
    for line in (here/'targets.txt').read_text().splitlines():
        if not line or line.startswith('#'):
            continue
        bundle, kind, package, *names = line.split()
        for name in names:
            key = (bundle, name)
            if key in assignments or kind not in labels:
                raise ValueError(line)
            assignments[key] = (package, kind)
    return assignments


def report(check_readme=False):
    mapping = targets()
    packages = {str(p.parent.relative_to(root/'blood')) for p in (root/'blood').rglob('package.blood')}
    counts = defaultdict(Counter)
    detail = defaultdict(list)
    for cert in sorted((here/'cic').rglob('*.bproof')):
        log = cert.with_suffix('.log')
        for name,goals in re.findall(r'^PROVED (\S+) \[pCIC total\]: goals=(\d+)/',log.read_text(),re.M):
            key = (cert.stem, name.removeprefix('vproof.'))
            package,kind = mapping.pop(key)
            if package not in packages | {'mac/blood-ffi','std'}:
                raise ValueError(package)
            counts[package][kind]+=1
            detail[package].append(f'[{key[0]}](%s) `{key[1]}` ({labels[kind]}, {goals})' % log.relative_to(here))
    if mapping:
        raise ValueError(f'Missing contracts {mapping}')
    answer = ['# Blood proof inventory','',
        'Each row groups contract checks by the primary package. A function uses an extracted implementation with any namespace or type adaptations described in the suite. A projection keeps only selected inputs or branches. A model represents a separate transition or comparison. Reference targets encode upstream behavior. Each link gives the contract name, scope and goal count.','',
        'The denominator includes every package manifest under `blood/`, including tools and UI packages. One function can be checked more than once under different domains. Shared copies are counted at their primary location. A dash means no contract assigned here. Regression counts cover only the separate core package sweep. A harness link records a comparison project and its Vulti revision where present, without implying that it passed.','']
    regressions=json.loads((here/'regressions.json').read_text())
    for section,group in [('Packages',sorted(packages)),('Additional inputs',['mac/blood-ffi','std'])]:
        answer.extend([f'## {section}', '', '| Package | Harness | Regression tests | Contract checks |','| --- | --- | ---: | --- |'])
        for pkg in group:
            path='blood/'+pkg if pkg in packages else pkg
            h='harness' if pkg=='usage' else 'harness-'+pkg
            manifest=root/h/'Cargo.toml'
            link='—'
            if manifest.is_file():
                dep=tomllib.loads(manifest.read_text()).get('dependencies',{}).get('vulti-core',{})
                pin=dep.get('rev','')[:8] if isinstance(dep,dict) else ''
                link=f'[{pin or "manifest"}](../{h}/Cargo.toml)'
            tests='—'
            if pkg in regressions:
                tests=re.search('passed=(\\d+)',regressions[pkg]['test'][1])[1]
            title=pkg if pkg=='std' else f'[{pkg}](../{path}/)'
            answer.append(f'| {title} | {link} | {tests} | '+('<br>'.join(detail[pkg]) or '—')+' |')
        answer.append('')
    totals=sum(counts.values(),Counter())
    reached=sum(bool(counts[p]['I']+counts[p]['P']) for p in packages)
    summary = (f"**{reached} of {len(packages)} Blood packages** have at least one function or projection check. "
               f"The {sum(totals.values())} contract checks include {totals['I']} extracted functions, "
               f"{totals['P']} projections, {totals['R']} reference targets, {totals['M']} models and "
               f"{totals['S']} standard library checks.")
    uncovered = sorted(p for p in packages if not (counts[p]['I'] or counts[p]['P']))
    answer[2:2] = [summary, '',
        'See [remaining proof gaps](README.md#remaining-security-work) for missing end-to-end comparisons and trusted assumptions.', '',
        f'## {len(uncovered)} packages without a function or projection check', '',
        'These packages may have models, reference checks or runtime tests. Shared implementations are counted at their primary location.', '',
        ', '.join(f'[`{pkg}`](../blood/{pkg}/)' for pkg in uncovered), '',
        '## Reading the inventory', '']
    if check_readme and summary not in (root/'verification/PORTS.md').read_text():
        raise ValueError('Update PORTS.md coverage summary to match COVERAGE.md')
    print(len(packages),'packages,',reached,'with function or projection checks.',dict(totals))
    return '\n'.join(answer)


if __name__=='__main__':
    text=report()
    path=here/'COVERAGE.md'
    if sys.argv[1:]==['--write']:
        path.write_text(text)
    elif path.read_text()!=text:
        sys.exit('Proof inventory changed. Review targets.txt and regenerate with --write.')
