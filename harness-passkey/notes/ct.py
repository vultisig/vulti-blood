import re,sys
funcs={}
cur=None
for line in open(sys.argv[1]):
    line=line.rstrip('\n')
    if line.endswith(':') and not line.startswith(('0','\t',' ')):
        cur=line[:-1]; funcs[cur]=[]; continue
    if cur and re.match(r'^[0-9a-f]{16}\t',line):
        funcs[cur].append(line)
pat=re.compile(r'\t(b\.\w+|cbz|cbnz|tbz|tbnz|udiv|sdiv)\b')
want=sys.argv[2:]
for name,ins in funcs.items():
    short=re.sub(r'\$[0-9a-f]{32}','',name).replace('_blood$passkey_','')
    if not any(w==short or (w.endswith('*') and short.startswith(w[:-1])) for w in want): continue
    hits=[l for l in ins if pat.search(l)]
    kinds={}
    for l in hits:
        k=pat.search(l).group(1); kinds[k]=kinds.get(k,0)+1
    calls=sorted(set(re.sub(r'\$[0-9a-f]{32}','',m.group(1)).replace('_blood$passkey_','') for l in ins for m in [re.search(r'\tbl\t(\S+)',l)] if m))
    print(f"{short}: {len(ins)} instr, branches/div {kinds}")
    if '-c' in want: print("   calls:",calls)
    if '-v' in want:
        for l in hits: print("   ",l)
