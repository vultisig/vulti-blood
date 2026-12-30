from pathlib import Path
import sys,shutil
src,out=map(Path,sys.argv[1:])
pkg=out/'apps/vproof'
here=Path(__file__).resolve().parent
(pkg/'specs').mkdir(parents=True,exist_ok=True)
(pkg/'proofs').mkdir(exist_ok=True)
shutil.copyfile(here.parent/'time/package.blood',pkg/'package.blood')
text=(src/'blood/mlkem/poly.blood').read_text()
i=text.index('@inline(always)\n@overflow(wrap)\nfn decompress(')
(pkg/'body.blood').write_text('namespace vproof\n'+text[i:text.index('\n}',i)+2]+'\n')
shutil.copyfile(here.parent/'crypto/open/decompress_spec.blood',pkg/'specs/decompress_spec.blood')
def proof(n):
    v=2**(n-1)
    big=2**64
    return f'''{{
      rw [hd];
      have half : (Eq.{{1}} Nat (Nat.mod (Nat.shiftLeft 1 (Nat.mod (Nat.mod (Nat.sub (Nat.add {n} {big}) (Nat.mod 1 {big})) {big}) 64)) {big}) {v}) := {{ rfl }};
      rw [half];
      have amount : (Eq.{{1}} Nat (Nat.mod {n} 64) {n}) := {{ rfl }};
      rw [amount];
      have a : (Nat.lt (Nat.mul y 3329) {big}) := {{ omega }};
      have b : (Nat.lt (Nat.add (Nat.mul y 3329) {v}) {big}) := {{ omega }};
      rw [(Blood.Arith.nat_mod_eq_of_lt (Nat.mul y 3329) {big} a)];
      rw [(Blood.Arith.nat_mod_eq_of_lt (Nat.add (Nat.mul y 3329) {v}) {big} b)];
      rw [(Blood.Arith.nat_shiftRight_eq (Nat.add (Nat.mul y 3329) {v}) {n})];
      have prod : (Eq.{{1}} Nat (Nat.mul y 3329) (Nat.mul 3329 y)) := {{ ring }};
      rw [prod];
      have div : (Eq.{{1}} Nat (Nat.pow 2 {n}) {2**n}) := {{ rfl }};
      rw [div];
      auto
    }}'''
(pkg/'proofs/decode.proof').write_text(f'''goal vproof.decompress.returns {{
  intro y hy d hdmax pre;
  cases pre {{
    inl pair => cases pair {{
      inl a => cases a {{ intro hd h => {proof(4)} }},
      inr b => cases b {{ intro hd h => {proof(10)} }}
    }},
    inr c => cases c {{ intro hd h => {proof(1)} }}
  }}
}}
''')
