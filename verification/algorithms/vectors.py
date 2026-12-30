"""Translate pinned NIST ACVP cases to pure Blood fixture calls, with no Vulti oracle."""
import json
from pathlib import Path
import sys
from collections import Counter

src, dest = map(Path, sys.argv[1:])
cases = []
controls = {}
counts = Counter()
skips = Counter()

def keyed(rows, key):
    result = {row[key]: row for row in rows}
    if len(result) != len(rows):
        raise ValueError(f"Duplicate {key}")
    return result

def emit(call, *args):
    def encode(a):
        if type(a) is bool:
            return str(a).lower()
        return '"' + bytes.fromhex(a).hex() + '"'
    counts[call] += 1
    invocation = lambda values: call + '(' + ', '.join(map(encode, values)) + ')'
    cases.append((file, group_id, case_id, invocation(args)))
    if call not in controls:
        changed = list(args)
        last = changed[-1]
        if type(last) is bool:
            changed[-1] = not last
        else:
            b = bytearray.fromhex(last)
            b[-1] ^= 1
            changed[-1] = b.hex()
        controls[call] = invocation(changed)

for filename in sorted(src.glob('ML-*/prompt.json')):
    file = filename.parent.name
    if not file.endswith(('FIPS203','FIPS204','FIPS203-tr1','FIPS204-tr1')):
        continue
    asks = keyed(json.loads(filename.read_text())['testGroups'], 'tgId')
    wants = keyed(json.loads((filename.parent/'expectedResults.json').read_text())['testGroups'], 'tgId')
    if asks.keys() != wants.keys():
        raise ValueError(file)
    for group_id, g in asks.items():
        if g['parameterSet'] not in ('ML-KEM-768','ML-DSA-65'):
            continue
        questions = keyed(g['tests'], 'tcId')
        answers = keyed(wants[group_id]['tests'], 'tcId')
        if questions.keys() != answers.keys():
            raise ValueError((file, group_id))
        for case_id, q in questions.items():
            w = answers[case_id]
            if g.get('preHash') == 'preHash':
                skips['preHash'] += 1
            elif g.get('externalMu'):
                skips['externalMu'] += 1
            elif 'ML-KEM-keyGen' in file:
                emit('kem_keys',q['d'],q['z'],w['ek'],w['dk'])
            elif 'ML-DSA-keyGen' in file:
                emit('dsa_keys',q['seed'],w['pk'],w['sk'])
            elif 'ML-DSA' in file:
                ext = {'external':True,'internal':False}[g['signatureInterface']]
                ctx = q['context'] if ext else ''
                if 'sigGen' in file:
                    seed = g.get('keyFormat') == 'seed'
                    rnd = '00' * 32 if g['deterministic'] else q['rnd']
                    emit('signature',q['seed' if seed else 'sk'],seed,q['message'],ctx,ext,rnd,w['signature'])
                else:
                    emit('verdict',q['pk'],q['message'],ctx,ext,q['signature'],w['testPassed'])
            elif g['function'] == 'encapsulation':
                emit('encap',q['ek'],q['m'],w['c'],w['k'])
            elif g['function'] == 'decapsulation':
                seed = g.get('keyFormat') == 'seed'
                emit('decap',q['d']+q['z'] if seed else q['dk'],seed,q['c'],w['k'])
            elif g['function'] == 'encapsulationKeyCheck':
                emit('ek_check',q['ek'],w['testPassed'])
            elif g['function'] == 'decapsulationKeyCheck':
                emit('dk_check',q['dk'],w['testPassed'])
            else:
                raise ValueError((file, group_id))
if counts != dict(kem_keys=25, encap=50, decap=52, ek_check=20, dk_check=20,
                  dsa_keys=25, signature=180, verdict=30) or skips != dict(preHash=105,externalMu=105):
    raise ValueError((counts, skips))

# Keep the dispatch functions small. Use the published case ID in every failure.
lines = ['namespace kat']
for offset in range(0,len(cases),16):
    lines.append(f'fn chunk{offset}(i: u64) -> bool {{ match i {{')
    for i, (_,_,_,call) in enumerate(cases[offset:offset+16],offset):
        lines.append(f'    {i} => {call},')
    lines.append('    _ => false,\n} }')
lines.append('fn run_case(i: u64) -> bool { match i / 16 {')
for offset in range(0,len(cases),16):
    lines.append(f'    {offset//16} => chunk{offset}(i),')
lines.append('    _ => false,\n} }')
lines.append('fn label(i: u64) -> str { match i {')
for i, (file,g,c,_) in enumerate(cases):
    lines.append(f'    {i} => "{file} tgId {g} tcId {c}",')
lines.append('    _ => "unmapped",\n} }')
lines.append('test "altered answers must fail in each of the eight operation classes" {')
for call in controls.values():
    lines.append(f'    assert !{call}')
lines.append('}')
dest.write_text('\n'.join(lines)+'\n')
print('Selected',dict(counts),'Unsupported',dict(skips))
