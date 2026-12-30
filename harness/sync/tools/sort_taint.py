#!/usr/bin/env python3
"""Sorts what harness/ct's tools/taint.py found in src/bin/secrets.rs by whose
code it is in. A sync reads and writes entries with keys: everything decrypted
is marked too, and is handled as text, as serde_json does. What matters is what
the KEYS do, and only the cryptography below sync.rs's part has them: each place
there is listed, to be read. The rest is counted.

    python3 -I harness/sync/tools/sort_taint.py <taint.txt>"""
import collections
import re
import sys

KINDS = [
    ('cryptography', r'^sync_sync\.vault\.(seal3|vault3|pqid|xchacha|shares\.(p384|c384|p256|c256|rng))\b|^std\.crypto\.(?!Sha256|sha256)|^__blood_(?!sha256)'),
    ('SHA-256 (of texts, records and messages)', r'^std\.crypto\.(Sha256|sha256)|^__blood_sha256'),
    ("sync.rs's own part", r'^sync_sync\.(?!vault\.|seam|login_page)'),
    ("vault.rs's part", r'^sync_sync\.vault\.(UnlockedVault|VaultPublic|[a-z_]+(\+|$|_[0-9a-f]{8,}))'),
    ('entries, JSON, merge, sites as text', r'^sync_sync\.(vault\.|login_page)'),
    ('the harness and its suffix list', r'^sync_sync\.seam|^secrets|^psl|^vy_|^core\['),
    ('std (text, maps, copying)', r'^std\.|^\(a system library\)|^_'),
]
kinds = collections.OrderedDict((k, collections.OrderedDict()) for k, _ in KINDS)
kinds['other'] = collections.OrderedDict()
for line in open(sys.argv[1]):
    m = re.match(r'^  blood: (\w+) (.*?)\+0x([0-9a-f]+)  `(.*?)`(?:  < (.*?))?  \[', line)
    if not m:
        continue
    kind = next((k for k, r in KINDS if re.search(r, m[2])), 'other')
    kinds[kind].setdefault((m[1], m[2]), []).append((m[3], m[4], m[5] or ''))
for k, found in kinds.items():
    places = sum(len(v) for v in found.values())
    b = sum(len(v) for (w, _), v in found.items() if w == 'branch')
    print(f'{k}: {places} places in {len({f for _, f in found})} functions, {b} of them branches')
    if k in ('cryptography', 'other'):
        for (what, f), v in found.items():
            print(f'    {what} in {f}: ' + '; '.join(f'+{o} {i}' for o, i, _ in v[:6]) + (f'; and {len(v) - 6} more' if len(v) > 6 else ''))
