"""osread.py KIND SIZE STAMPS SAMP : one run -> lines kind size step measure ms. STAMPS: the app's log (Blood `time` lines, or Swift STAMP lines).
drawn    from the click to the end of the first drawing that shows it, by the app's own clock
rows     Blood with jobs on threads: the click to the first drawing with one login more (the app's clock)
settled  what the app's own harness calls so (Swift: the end of the last main-loop turn of 8 ms; Blood: nothing left to do)
main     from outside: the click to the end of the last stretch of 8 ms or more in which the first thread was running (gaps up to 1 ms joined), inside the window
mainms   from outside: how long the first thread was in the running state, click to idle
cpu      from outside: CPU of the whole process, click to idle, less what it uses at rest (its use in the "rest" second before, per ms)
idle     when: the first moment after which the process uses under 3 ms of CPU in each of the next ten 100 ms
"""
import bisect, sys
kind, size, stamps, samp = sys.argv[1:5]
steps = []
for l in open(stamps, errors='replace'):
    a = l.rstrip('\n').split('\t')
    if a[0] == 'time' and len(a) >= 6:
        f = int(a[4]); d = {'drawn': int(a[2]), 'settled': int(a[3])}
        if len(a) > 6 and int(a[6]) > f: d['rows'] = int(a[6]) - f
        steps.append((a[1], f, d))
    if a[0] == 'STAMP': f = int(a[2]); steps.append((a[1], f, {'drawn': int(a[3]) - f, 'settled': int(a[4]) - f}))
S = [tuple(map(int, l.split())) for l in open(samp) if l.count('\t') == 3 and l.endswith('\n')]
T = [s[0] for s in S]
def cpu(t):
    i = min(max(bisect.bisect_right(T, t) - 1, 0), len(S) - 1); return S[i][1]
WANT = ('login: opened', 'login: opened again', 'login: a new one saved')
def rate():
    for n, f, d in steps:
        if n == 'rest': return (cpu(f + 1_900_000) - cpu(f + 100_000)) / 1_800_000
    return 0
base = rate()
print(f"{kind}\t{size}\trest\tcpu ms a second\t{base * 1000:.2f}")
for n, f, d in steps:
    if n not in WANT: continue
    end = f; k = f
    while True:   # the last 100 ms of work before a second of rest
        nxt = [cpu(k + (j + 1) * 100_000) - cpu(k + j * 100_000) for j in range(10)]
        busy = [j for j, u in enumerate(nxt) if u >= 3000]
        if not busy: break
        k += (busy[-1] + 1) * 100_000
    end = k
    # in the last 100 ms: where the CPU's own steps stopped
    lo = bisect.bisect_left(T, f); hi = bisect.bisect_left(T, end)
    fin = cpu(end); i = hi
    while i > lo and S[i - 1][1] >= fin - 300: i -= 1
    done = T[min(i, len(T) - 1)]
    out = dict(d); out['cpu'] = cpu(end) - cpu(f) - base * (end - f); out['idle'] = max(done - f, 0)
    on = None; off = None; last = 0; runms = 0; big = []
    for x in range(max(lo, 1), min(hi + 1, len(S))):
        if S[x][3]:
            runms += S[x][0] - S[x - 1][0]
            if on is None: on = S[x][0]
            off = S[x][0]
        elif on is not None and S[x][0] - off > 1000:
            if off - on >= 8000: big.append((on - f, off - f))
            on = None
    if on is not None and off - on >= 8000: big.append((on - f, off - f))
    out['main'] = big[-1][1] if big else 0; out['mainms'] = runms; out['turns'] = len(big) * 1000
    out['longest'] = max([b - a for a, b in big], default=0)
    for m in ('drawn', 'rows', 'settled', 'main', 'mainms', 'longest', 'turns', 'cpu', 'idle'):
        if m in out: print(f"{kind}\t{size}\t{n}\t{m}\t{out[m] / 1000:.2f}")
