# timeline.py apply <worktree> | show <log>: timestamps in hostEmergency and the "silent guest" check. Scratch worktrees only.
import sys
if sys.argv[1]=='apply':
    w=sys.argv[2]; p=w+'/android/vault/src/main/java/com/vulti/engine/Engine.kt'; s=open(p).read()
    i=s.index('fun hostEmergency('); j=s.index('.also { if (it is Outcome.EmergencyKeyMade) it.vault = opened',i); b=s[i:j]
    m=lambda t:f'System.err.println("TL $myName {t} ${{System.currentTimeMillis()}}")'
    for a,t in(('expect(g, "emergency_ready")','guest-ready'),('var decoyPicture: HiddenPicture? = null','host-finalized')):
        assert a in b; b=b.replace(a,a+'\n            '+m(t),1)
    for a,t in(('// 3. Each guest gets the dealings','dealings-in'),('fun finalize(id: Int)','guests-finalized'),('// 4-5. The guests save on the commit','key-sealed'),
               ('val partials = mutableListOf','host-saved'),('// A guest that did not confirm does not end','wait-over'),('val link = if (made is','done-sent'),('// Two devices: the key screens end','vault-open')):
        assert a in b; b=b.replace(a,m(t)+'\n            '+a,1)
    open(p,'w').write(s[:i]+b+s[j:])
    p=w+'/android/engine-test/PrevShareTests.kt'; t=open(p).read(); a='        val h = outH.poll(savedMs + 2_000'
    assert t.count(a)==1; k=t.index(a); t=t[:k]+'        System.err.println("TL test T0 $t0")\n'+t[k:]
    c='        val g = outB.next(); val late3 = outC.next()'; k=t.index(c,k); t=t[:k]+'        System.err.println("TL test TOOK $took")\n'+t[k:]
    open(p,'w').write(t)
else:
    L=[l.split() for l in open(sys.argv[2]) if l.startswith('TL ')]; k=[n for n,l in enumerate(L) if l[1:3]==['test','T0']][0]; last=t0=int(L[k][3])
    for l in L[k+1:]:
        if l[1:3]==['test','TOOK']: print('TOOK',l[3]); break
        v=int(l[-1]); print(f"{l[-2]} +{v-last}",end=' | '); last=v
