#!/usr/bin/env python3
"""Finds in Blood's IR what the 0.0.21/0.0.22 "triangular pair loop" pass did.

  python3 -I scan_ir.py IR_DIR...     each: a folder emit_all.sh wrote

For each package: functions looked at, and every function with
  TRIM   `%trm_N = usub.sat(n, 1)`: the rewritten outer bound (the miscompile, if the index is carried)
  ALIAS  `blood.tri.*` scopes: seq[i] and seq[j] promised not to overlap
Also counts vector `*.with.overflow` calls (upstream 5140).
"""
import re, sys, glob, os
define = re.compile(r'^define .*?@("?)([^"( ]+)\1\(')
tot = [0, 0, 0, 0]
for top in sys.argv[1:]:
    print(f"# {top}")
    for pk in sorted(d for d in glob.glob(top + '/*') if os.path.isdir(d)):
        fns, trim, alias, simd = 0, {}, {}, {}
        for ll in sorted(glob.glob(pk + '/**/*.ll', recursive=True)):
            text = open(ll, encoding='utf-8', errors='replace').read()
            # scope lists that belong to the triangular scopes: metadata nodes naming blood.tri, and lists of them
            tri = set(re.findall(r'^(!\d+) = .*blood\.tri\.', text, re.M))
            if tri:
                for m in re.finditer(r'^(!\d+) = (?:distinct )?!\{(![\d]+(?:, ![\d]+)*)\}$', text, re.M):
                    if set(m[2].split(', ')) <= tri: tri.add(m[1])
            fn = None
            for line in text.split('\n'):
                if line.startswith('define '):
                    fns += 1; m = define.match(line); fn = m[2] if m else line[:120]
                elif fn and '%trm_' in line and 'usub.sat' in line: trim[fn] = trim.get(fn, 0) + 1
                elif fn and tri and 'noalias.scope.decl' in line and set(re.findall(r'!\d+', line)) & tri:
                    alias[fn] = alias.get(fn, 0) + 1
                elif fn and re.search(r'call .*with\.overflow\.(nx)?v\d', line):
                    simd[fn] = simd.get(fn, 0) + 1
        print(f"{os.path.basename(pk)}: {fns} functions, TRIM {sum(trim.values())}, ALIAS {sum(alias.values())}, checked SIMD {sum(simd.values())}")
        for tag, d in (('TRIM', trim), ('ALIAS', alias), ('SIMD', simd)):
            for f, n in sorted(d.items()): print(f"    {tag} {n} {f}")
        for i, v in enumerate((fns, sum(trim.values()), sum(alias.values()), sum(simd.values()))): tot[i] += v
print(f"total: {tot[0]} functions, TRIM {tot[1]}, ALIAS {tot[2]}, checked SIMD {tot[3]}")
