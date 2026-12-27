import re,sys,collections
E='SCRATCH/e94/dk/'
for N in sys.argv[1:]:
    c=collections.defaultdict(collections.Counter); lost=[]
    for l in open(E+N+'.out',errors='replace'):
        m=re.match(r'dk J (\S+(?: slow| flick| burst)?) (kept|LOST|ODD.*?) \| press taken (\d+), key (\d) active (\d), resigned in it (\d+).*?bent (\d+)',l)
        if not m:
            if ' J ' in l or 'NOT FOUND' in l and 'Got it' not in l: c['?'][l.strip()[:60]]+=1
            continue
        k,o,got,key,act,res,bent=m.groups(); o='kept' if o=='kept' else ('LOST' if o=='LOST' else 'ODD')
        c[k][o+(' with a resign' if int(res) else '')+(' BENT' if int(bent) else '')]+=1; c[k]['key at the press']+=int(key)
        if o!='kept': lost.append(l.strip())
    print(N); [print('  ',k,dict(sorted(v.items()))) for k,v in c.items()]; [print('     ',x) for x in lost]
