"""count.py <test log>...: comparisons and mismatches a harness's run printed, summed; lines it cannot read are named."""
import re, sys
for f in sys.argv[1:]:
    c = m = ref = 0; odd = []
    for l in open(f, errors='replace'):
        if 'mismatch' not in l.lower() or l.startswith('test ') or 'hash mismatch' in l or 'EpochMismatch' in l: continue
        a = re.search(r'compar(?:ed|isons)[ =]()?(\d[\d,]*\d|\d)', l) or re.search(r'()?\b(\d[\d,]*) comparisons', l)
        b = re.search(r'mismatches[ =]()?(\d+)', l) or re.search(r'()?\b(\d[\d,]*) mismatches', l)
        if b is None: odd.append(l.strip()[:90]); continue
        n = lambda x: int((x.group(1) or x.group(2)).replace(',', ''))
        m += n(b)
        if a: c += n(a)
        else:
            a = re.search(r'([\d,]+) cases|cases[ =]([\d,]+)', l)
            if a: c += n(a)
            else: odd.append(l.strip()[:90])
    print(f"{f.split('/')[-1]}: {c:,} compared, {m} mismatches" + (f"; not read: {odd[:3]}" if odd else ''))
