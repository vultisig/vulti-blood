# Which ways to write a wipe reach the value itself, on 0.0.22, 0.0.23 and 0.0.25. Paths are of the machine it was written on.
import subprocess,os,re
P={
'index_vec':('let c = all[0]; std.Vec.zeroize(mut c)',),
'index_str':('let c = ss[0]; std.text.zeroize(mut c)',),
'field':('let c = b.t; std.text.zeroize(mut c)',),
'for_let':('for x in all { let c = x; std.Vec.zeroize(mut c) }',),
'for_direct':('for x in all { std.Vec.zeroize(mut x) }',),
'for_method':('for x in all { x.zeroize() }',),
'for_str':('for x in ss { std.text.zeroize(mut x) }',),
'for_field':('for x in bs { std.text.zeroize(mut x.t) }',),
'index_field':('let c = bs[0].t; std.text.zeroize(mut c)',),
'index_struct':('let c = bs[0]; std.text.zeroize(mut c.t)',),
'tuple':('let (c, _) = ps[0]; std.text.zeroize(mut c)',),
'for_tuple':('for (c, _) in ps { std.text.zeroize(mut c) }',),
'if_some':('if o is .Some(c) { std.text.zeroize(mut c) }',),
'if_some_let':('if o is .Some(c) { let d = c; std.text.zeroize(mut d) }',),
'get':('if ss.get(0) is .Some(c) { let d = c; std.text.zeroize(mut d) }',),
'direct_index':('std.text.zeroize(mut ss[0])',),
'mut_param_index':('W',),
}
T='''namespace w
struct B { t: str }
test "%s" {
    let L = "abcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyz"
    let all: Vec<Vec<u8>> = [std.Vec.filled(40, 7)]
    let ss: Vec<str> = [L.clone()]
    let bs: Vec<B> = [B { t: L.clone() }]
    let ps: Vec<(str, u64)> = [(L.clone(), 1)]
    let o: Option<str> = .Some(L.clone())
    let b = B { t: L.clone() }
    %s
    let left = %s
    assert left
}
'''
left={'index_vec':'all[0].len() == 40 && all[0][20] == 7','for_let':0,'for_direct':0,'for_method':0}
def leftof(n):
    if n in('index_vec','for_let','for_direct','for_method'): return 'all[0].len() == 40 && all[0][20] == 7'
    if n in('field',): return 'b.t.contains("xyzabc")'
    if n in('for_field','index_field','index_struct'): return 'bs[0].t.contains("xyzabc")'
    if n in('tuple','for_tuple'): return 'ps[0].0.contains("xyzabc")'
    if n.startswith('if_some'): return '(o ?? "").contains("xyzabc")'
    return 'ss[0].contains("xyzabc")'
B={'22':'/root/.blood/toolchains/v0.0.22/blood','23':'/opt/blood23/official/v0.0.23/blood','25':'/opt/blood23/plain25/blood'}
for n,(c,) in P.items():
    if c=='W': continue
    open('w.blood','w').write(T%(n,c,leftof(n))); r=[]
    for v,b in B.items():
        e=dict(os.environ,BLOOD_TOOLCHAIN_AUTO='0',BLOOD_OFFLINE='1',BLOOD_JOBS='2',BLOOD_CACHE_DIR='/opt/blood23/p%sc'%v); e.pop('BLOOD_STD_STORE',None)
        if v=='25': e['BLOOD_STD_STORE']='/opt/blood23/plain25/std-store'
        o=subprocess.run([b,'test'],env=e,capture_output=True,text=True); t=o.stdout+o.stderr
        m=re.search(r'rejected (\w+)',t) or re.search(r'BIR ownership rule (\w+)',t)
        r.append(v+': '+('NOT WIPED' if 'passed=1' in t else 'wiped' if 'failed=1' in t else 'refused '+(m.group(1) if m else t[-150:])))
    print(f'{n:14} {c:62} ',' | '.join(r),flush=True)
