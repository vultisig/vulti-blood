"""Generate small hand proof templates with explicit repeated pCIC terms."""
from pathlib import Path
import sys

def choose(test,yes,no):
    return f'(Bool.rec.{{1}} (fun flag : Bool => Nat) {no} {yes} {test})'

def reduced(x):
    return choose(f'(Nat.ble 3329 {x})',f'(Nat.sub {x} 3329)',x)

def triplet(a,b,c):
    return f'(Nat.add {a} (Nat.add (Nat.mul 256 {b}) (Nat.mul 65536 {c})))'

def pack(x,y):
    return triplet(f'(Nat.mod {x} 256)',f'(Nat.add (Nat.div {x} 256) (Nat.mul (Nat.mod {y} 16) 16))',f'(Nat.div {y} 16)')

def code(x,y):
    return f'(Nat.add {x} (Nat.mul 4096 {y}))'

def decode(a,b,c):
    return f'(Nat.add {a} (Nat.mul 256 (Nat.mod {b} 16)))',f'(Nat.add (Nat.div {b} 16) (Nat.mul 16 {c}))'

def port(x,y,acc):
    return choose(f'(Nat.ble 3329 {x})','0',choose(f'(Nat.ble 3329 {y})','0',acc))

def rust(word,x,y,acc):
    return choose(f'(Nat.beq {word} {pack(reduced(x),reduced(y))})',acc,'0')

def reduction_case(x,y):
    ux,uy=('x' if not x else '(Nat.sub x 3329)'),('y' if not y else '(Nat.sub y 3329)')
    flag='false' if x or y else 'true'
    prep=''
    for name,bad in [('x',x),('y',y)]:
        if bad:
            prep+=f'''have le{name} : (Nat.le 3329 {name}) := {{ omega }};
        have sub{name} : ((Nat.add (Nat.sub {name} 3329) 3329) = {name}) := {{ exact (Nat.sub_add_cancel {name} 3329 le{name}) }};
        '''
    tc='omega' if not (x or y) else f'''have ne : (Not ({code('x','y')} = {code(ux,uy)})) := {{ intro eq; omega }};
        exact (Blood.Arith.nat_beq_false_of_ne {code('x','y')} {code(ux,uy)} ne)'''
    return f'''{{
        rw [hx, hy]; {prep}
        have test : ((Nat.beq {code('x','y')} {code(ux,uy)}) = Bool.{flag}) := {{ {tc} }};
        rw [test]; rfl
    }}'''

a,b,c='a','b','c'
x,y=decode(a,b,c)
proof=f'''
theorem vproof.pair :
    (forall x : Nat, forall y : Nat, forall acc : Nat,
        ({port('x','y','acc')} =
         {rust(code('x','y'),'x','y','acc')})) := {{
    intro x y acc;
    rw [(Proofs.vproof.repack {reduced('x')} {reduced('y')})];
    cases hx : (Nat.ble 3329 x) {{
        true => cases hy : (Nat.ble 3329 y) {{
            true => {reduction_case(True,True)},
            false => {reduction_case(True,False)}
        }},
        false => cases hy : (Nat.ble 3329 y) {{
            true => {reduction_case(False,True)},
            false => {reduction_case(False,False)}
        }}
    }}
}}

theorem vproof.bytes :
    (forall a : Nat, forall b : Nat, forall c : Nat, forall acc : Nat,
       ({port(x,y,'acc')} =
        {rust(triplet(a,b,c),x,y,'acc')})) := {{
    intro a b c acc;
    have bsplit : ((Nat.add (Nat.mod b 16) (Nat.mul 16 (Nat.div b 16))) = b) := {{
        exact (Nat.mod_add_div b 16)
    }};
    have origin : ({triplet(a,b,c)} = {code(x,y)}) := {{ omega }};
    rw [origin];
    exact (Proofs.vproof.pair {x} {y} acc)
}}
'''


def triple(i):
    return [f'(key (Nat.add (Nat.mul 3 {i}) {j}))' for j in range(3)]

def scan(is_rust,n):
    a,b,c = triple('idx')
    x,y = decode(a,b,c)
    step = rust(triplet(a,b,c),x,y,'acc') if is_rust else port(x,y,'acc')
    return f'(Nat.rec.{{1}} (fun i : Nat => Nat) 1 (fun idx : Nat => fun acc : Nat => {step}) {n})'

def step(is_rust):
    a,b,c = triple('k')
    x,y = decode(a,b,c)
    acc = scan(is_rust,'k')
    return rust(triplet(a,b,c),x,y,acc) if is_rust else port(x,y,acc)

proof+=f'''
theorem vproof.prefix :
    (forall key : (forall offset : Nat, Nat), forall n : Nat,
        ({scan(False,'n')} =
         {scan(True,'n')})) := {{
    intro key n;
    induction n {{
        zero => {{ rfl }},
        succ k ih => {{
            have next : ({step(False)} =
                         {step(True)}) := {{
                rw [ih]; exact (Proofs.vproof.bytes {' '.join(triple('k'))} {scan(True,'k')})
            }};
            exact next
        }}
    }}
}}

theorem vproof.mlkem768 :
    (forall key : (forall offset : Nat, Nat),
        ({scan(False,384)} =
         {scan(True,384)})) := {{
    intro key;
    exact (Proofs.vproof.prefix key 384)
}}
'''

# The 32 seed bytes are copied unchanged. Treat the suffix as one opaque
# natural so its representation is immaterial to the equality check.
gate='(Nat.beq size 1184)'
left=choose(gate,scan(False,384),'0')
right=choose(gate,choose('(Nat.beq seed seed)',scan(True,384),'0'),'0')
proof+=f'''
theorem vproof.admission :
    (forall key : (forall offset : Nat, Nat), forall size : Nat, forall seed : Nat,
        ({left} =
         {right})) := {{
    intro key size seed;
    have suffix : ((Nat.beq seed seed) = Bool.true) := {{ omega }};
    rw [suffix, (Proofs.vproof.mlkem768 key)]; rfl
}}
'''
Path(sys.argv[1]).write_text('\n'.join(line.rstrip() for line in proof.splitlines())+'\n')
