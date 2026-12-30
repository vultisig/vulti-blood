"""Expand a four-word bitmap scan one arbitrary word at a time."""
from pathlib import Path
import sys

def update(w,a,x):
    return f'''(Bool.rec.{{1}} (fun b : Bool => Nat) {w} (Nat.lor {w} (Nat.pow 2 (Nat.mod {a} 64)))
         (Nat.beq (Nat.div {a} 64) (Nat.div {x} 64)))'''

def word(x,n):
    return f'''(Nat.rec.{{1}} (fun i : Nat => Nat) {update('0','0',x)}
            (fun index : Nat => fun acc : Nat => {update('acc','(ids index)',x)}) {n})'''

def clear(w,x):
    return f'((Nat.testBit {w} (Nat.mod {x} 64)) = Bool.false)'

def miss(n,x):
    return f'((Not (0 = {x})) && (forall earlierIndex : Nat, (Nat.lt earlierIndex {n}) -> (Not ((ids earlierIndex) = {x}))))'

def free(n,x):
    return f'(Iff {clear(word(x,n),x)} {miss(n,x)})'

proof=f'''
theorem vproof.insert :
    (forall w : Nat, forall a : Nat, forall x : Nat,
      (Iff {clear(update('w','a','x'),'x')}
         ({clear('w','x')} && (Not (a = x))))) := {{
    intro w a x;
    rw [(Proofs.vproof.write w a x)];
    split {{
        intro empty;
        split {{
            cases old : (Nat.testBit w (Nat.mod x 64)) {{
                true => {{ rw [old] at empty; rw [old]; exact empty }},
                false => {{ exact old }}
            }};
            intro eq;
            have same : ((Nat.beq a x) = Bool.true) := {{ omega }};
            rw [same] at empty;
            cases old : (Nat.testBit w (Nat.mod x 64)) {{
                true => {{ rw [old] at empty; contradiction }},
                false => {{ rw [old] at empty; contradiction }}
            }}
        }};
        intro both;
        cases both {{ intro old ne => {{ rw [old, (Blood.Arith.nat_beq_false_of_ne a x ne)]; rfl }} }}
    }}
}}

theorem vproof.free :
    (forall ids : (forall i : Nat, Nat), forall x : Nat, forall n : Nat,
        {free('n','x')}) := {{
    intro ids x n;
    induction n {{
        zero => {{
            have init : (Iff {clear(update('0','0','x'),'x')}
              ({clear('0','x')} && (Not (0 = x)))) := {{ exact (Proofs.vproof.insert 0 0 x) }};
            cases init {{ intro forward back => split {{
                intro start;
                have old : ({clear('0','x')} && (Not (0 = x))) := {{ exact (forward start) }};
                cases old {{ intro no valid => split {{ exact valid; intro i lt; omega }} }};
                intro ok;
                cases ok {{ intro valid none => {{
                    have both : ({clear('0','x')} && (Not (0 = x))) := {{
                        split {{ exact (Nat.zero_testBit (Nat.mod x 64)); exact valid }}
                    }};
                    exact (back both)
                }} }}
            }} }}
        }},
        succ k ih => {{
            have step : (Iff {clear(word('x','(Nat.succ k)'),'x')}
              ({clear(word('x','k'),'x')} && (Not ((ids k) = x)))) := {{
                exact (Proofs.vproof.insert {word('x','k')} (ids k) x)
            }};
            cases step {{ intro take give => cases ih {{ intro old prev => split {{
                intro yes;
                have both : ({clear(word('x','k'),'x')} && (Not ((ids k) = x))) := {{ exact (take yes) }};
                cases both {{ intro earlier last => {{
                    have ok : {miss('k','x')} := {{ exact (old earlier) }};
                    cases ok {{ intro valid none => split {{
                        exact valid;
                        intro i lt;
                        cases test : (Nat.beq i k) {{
                            true => {{ have eq : (i = k) := {{ omega }}; rw [eq]; exact last }},
                            false => {{
                                have ord : ((Nat.lt i k) || (Nat.lt k i)) := {{ exact (Blood.Arith.nat_of_beq_false_or i k test) }};
                                have small : (Nat.lt i k) := {{ cases ord {{ inl l => exact l, inr r => omega }} }};
                                exact (none i small)
                            }}
                        }}
                    }} }}
                }} }};
                intro good;
                cases good {{ intro valid none => {{
                    have oldgood : {miss('k','x')} := {{
                        split {{ exact valid; intro i lt; have bound : (Nat.lt i (Nat.succ k)) := {{ omega }}; exact (none i bound) }}
                    }};
                    have last : (Nat.lt k (Nat.succ k)) := {{ omega }};
                    have both : ({clear(word('x','k'),'x')} && (Not ((ids k) = x))) := {{
                        split {{ exact (prev oldgood); exact (none k last) }}
                    }};
                    exact (give both)
                }} }}
            }} }} }}
        }}
    }}
}}
'''

def allowed(i):
    return f'((Nat.land {word(f"(ids {i})",i)} (Nat.pow 2 (Nat.mod (ids {i}) 64))) = 0)'

def before(n):
    return f'(forall i : Nat, (Nat.lt i {n}) -> {allowed("i")})'

def after(n):
    return f'''(forall j : Nat, (Nat.lt j {n}) ->
      ((Not (0 = (ids j))) &&
        (forall i : Nat, (Nat.lt j i) -> (Nat.lt i {n}) -> (Not ((ids j) = (ids i))))) )'''

proof+=f'''
theorem vproof.fresh :
    (forall ids : (forall i : Nat, Nat), forall i : Nat,
       (Iff {allowed("i")} {miss("i","(ids i)")})) := {{
    intro ids i;
    have read : (Iff {allowed("i")} {clear(word("(ids i)","i"),"(ids i)")}) := {{
        exact (Proofs.vproof.read_clear {word("(ids i)","i")} (Nat.mod (ids i) 64))
    }};
    have free : {free("i","(ids i)")} := {{ exact (Proofs.vproof.free ids (ids i) i) }};
    cases read {{ intro rf rb => cases free {{ intro ff fb => split {{
        intro h; exact (ff (rf h));
        intro h; exact (rb (fb h))
    }} }} }}
}}

theorem vproof.equivalence :
    (forall ids : (forall i : Nat, Nat), forall need : Nat, forall haveCount : Nat,
     (Iff ((Nat.le need haveCount) && {before("need")})
          ((Nat.le need haveCount) && {after("need")}))) := {{
    intro ids need haveCount;
    split {{
        intro blood;
        cases blood {{ intro count each => split {{
            exact count;
            intro j used;
            have jstep : (Iff {allowed("j")} {miss("j","(ids j)")}) := {{ exact (Proofs.vproof.fresh ids j) }};
            cases jstep {{ intro valid backward => {{
                have fresh : {miss("j","(ids j)")} := {{ exact (valid (each j used)) }};
                cases fresh {{ intro nz absent => split {{
                    exact nz;
                    intro i earlier later;
                    have istep : (Iff {allowed("i")} {miss("i","(ids i)")}) := {{ exact (Proofs.vproof.fresh ids i) }};
                    cases istep {{ intro forward rev => {{
                        have rest : {miss("i","(ids i)")} := {{ exact (forward (each i later)) }};
                        cases rest {{ intro nonzero before => exact (before j earlier) }}
                    }} }}
                }} }}
            }} }}
        }} }};
        intro rust;
        cases rust {{ intro count each => split {{
            exact count;
            intro i used;
            have istep : (Iff {allowed("i")} {miss("i","(ids i)")}) := {{ exact (Proofs.vproof.fresh ids i) }};
            cases istep {{ intro forward rev => {{
                have all : {miss("i","(ids i)")} := {{
                    split {{
                        have current : ((Not (0 = (ids i))) &&
                            (forall j : Nat, (Nat.lt i j) -> (Nat.lt j need) -> (Not ((ids i) = (ids j))))) := {{ exact (each i used) }};
                        cases current {{ intro nonzero tail => exact nonzero }};
                        intro j earlier;
                        have usedj : (Nat.lt j need) := {{ omega }};
                        have old : ((Not (0 = (ids j))) &&
                            (forall k : Nat, (Nat.lt j k) -> (Nat.lt k need) -> (Not ((ids j) = (ids k))))) := {{ exact (each j usedj) }};
                        cases old {{ intro nz tail => exact (tail i earlier used) }}
                    }}
                }};
                exact (rev all)
            }} }}
        }} }}
    }}
}}
'''
Path(sys.argv[1]).write_text(proof)
