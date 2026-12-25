import subprocess,re,sys
def c(f,ns):
    r={};n=None
    for l in subprocess.run(['objdump','-d','--no-show-raw-insn',f],capture_output=True,text=True).stdout.splitlines():
        m=re.match(r'^[0-9a-f]+ <blood\$\w+?_('+ns+r'\..*?)\$[0-9a-f]{20,}',l)
        if re.match(r'^[0-9a-f]+ <',l): n=m and m.group(1)
        if n:
            r.setdefault(n,0)
            if re.search(r'\tj(?!mp)[a-z]+ ',l): r[n]+=1
    return r
for p in ('frost','p256','p384'):
    t={k:c(f'{p}_{a}/{b}.a',p) for k,a,b in (('stock, with black_box','b','d'),('stock, none','n','d'),('fork, none','n','nm'))}
    print(p,{k:sum(v.values()) for k,v in t.items()})
    ref=t['stock, with black_box']
    for fn in sorted(set().union(*t.values())):
        row=[t[k].get(fn,'-') for k in t]
        if len({x for x in row})>1: print('   ',fn[:60],row)
