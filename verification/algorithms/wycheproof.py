"""Wycheproof's ML-DSA-65 verification cases as Blood test rows. No Vulti code computes a verdict:
each row carries the published one. The ACVP verification cases have no signature whose only
fault is the size of z; these have 52 (InfinityNormViolation)."""
import json, sys
from collections import Counter
from pathlib import Path
source, dest = map(Path, sys.argv[1:])
data = json.loads((source/'mldsa_65_verify_test.json').read_text())
if data['algorithm'] != 'ML-DSA-65' or data['numberOfTests'] != 210:
    raise ValueError('Different Wycheproof file')
rows, flags = [], Counter()
for group in data['testGroups']:
    for t in group['tests']:
        if t['result'] not in ('valid', 'invalid'):
            raise ValueError(t['tcId'])
        valid = t['result'] == 'valid'
        norm = 'InfinityNormViolation' in t['flags']
        for f in t['flags']:
            flags[(t['result'], f)] += 1
        rows.append((int(t['tcId']), group['publicKey'], t['msg'], t.get('ctx', ''), t['sig'], valid, norm))
want = {('invalid','BoundaryCondition'):51, ('invalid','IncorrectPublicKeyLength'):4, ('invalid','IncorrectSignatureLength'):3,
        ('invalid','InfinityNormViolation'):52, ('invalid','InvalidContext'):5, ('invalid','InvalidHintsEncoding'):9,
        ('invalid','InvalidSignature'):49, ('invalid','ModifiedSignature'):8, ('invalid','ZeroPublicKey'):49,
        ('valid','BoundaryCondition'):24, ('valid','InvalidPrivateKey'):2, ('valid','ManySteps'):48,
        ('valid','ValidSignature'):66, ('valid','ZeroPublicKey'):2}
if dict(flags) != want or len(rows) != 210 or len({r[0] for r in rows}) != 210:
    raise ValueError(flags)
def call(r, valid=None):
    _, pk, msg, ctx, sig, v, norm = r
    v = v if valid is None else valid
    return f'wy("{pk}", "{msg}", "{ctx}", "{sig}", {str(v).lower()}, {str(norm).lower()})'
lines = ['namespace kat']
for offset in range(0, len(rows), 16):
    lines.append(f'fn wy_chunk{offset}(i: u64) -> bool {{ match i {{')
    for i, r in enumerate(rows[offset:offset+16], offset):
        lines.append(f'    {i} => {call(r)},')
    lines.append('    _ => false,\n} }')
lines.append('fn wy_case(i: u64) -> bool { match i / 16 {')
for offset in range(0, len(rows), 16):
    lines.append(f'    {offset//16} => wy_chunk{offset}(i),')
lines.append('    _ => false,\n} }')
lines.append('fn wy_id(i: u64) -> u64 { match i {')
for i, r in enumerate(rows):
    lines.append(f'    {i} => {r[0]},')
lines.append('    _ => 0,\n} }')
lines.append(f'const WY_CASES: u64 = {len(rows)}')
good = next(r for r in rows if r[5])
bad = next(r for r in rows if r[6])
lines.append('test "Wycheproof: an altered verdict must fail, for an accepted and for a rejected signature" {')
lines.append(f'    assert !{call(good, False)}')
lines.append(f'    assert !{call(bad, True)}')
lines.append('}')
dest.write_text('\n'.join(lines)+'\n')
valid = sum(r[5] for r in rows)
print(f'Wycheproof ML-DSA-65 verification: {len(rows)} cases ({valid} valid, {len(rows)-valid} invalid, {sum(r[6] for r in rows)} of them for the size of z)')
