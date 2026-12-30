from pathlib import Path
import sys,subprocess
root,out=map(Path,sys.argv[1:])
here=Path(__file__).resolve().parent
subprocess.run([sys.executable,'-B',here.parent/'quic_port/stage.py',root,out],check=True)
dst=out/'apps/vproof'
source=(root/'blood/net/iroh/quic/packet_number.blood').read_text()
expr,=[line.split('let near = ')[1] for line in source.splitlines() if 'let near = ' in line]
body=['namespace vproof']
spec=['namespace vproof']
for k in (8,16,24,32):
    w=1<<k
    h=(1<<64)-w
    projected=expr.replace('~(window - 1)',str(h)).replace('truncated',f'(number & {w-1})')
    body.append(f'''fn near{k}(expected: u64, number: u64) -> u64 {{
    {projected}
}}''')
    spec.append(f'''priv fn aligned{k}(expected: u64, number: u64, ret: u64) -> bool {{
    ret == (expected / {w}) * {w} + number % {w}
}}
@derive(Copy)
@verify.Contract(target: near{k}, post: aligned{k}, total: true)
priv struct Aligned{k} {{}}''')
(dst/'body.blood').write_text('\n'.join(body)+'\n')
(dst/'specs/number_spec.blood').write_text('\n'.join(spec)+'\n')
proof=(here/'align.proof').read_text()
for k in (8,16,24,32):
    w=1<<k
    h=(1<<64)-w
    hi=f'(Nat.mul (Nat.div x {w}) {w})'
    lo=f'(Nat.mod x {w})'
    proof+=f'''
goal vproof.near{k}.returns {{
    intro x hx n hn pre;
    have small : (Nat.lt {lo} {w}) := {{ omega }};
    have top : (Nat.lt {hi} 18446744073709551616) := {{ omega }};
    have clear : ((Nat.land {hi} {w-1}) = 0) := {{
        have mask : ((Nat.land {hi} {w-1}) = (Nat.mod {hi} {w})) := {{ exact (Blood.Arith.nat_land_mask {hi} {k}) }};
        rw [mask]; omega
    }};
    have low : ((Nat.land {lo} {w-1}) = {lo}) := {{ exact (Blood.Arith.nat_land_all_ones {lo} {k} small) }};
    have cover : ((Nat.land {hi} (Nat.lor {h} {w-1})) = {hi}) := {{ exact (Blood.Arith.nat_land_all_ones {hi} 64 top) }};
    have disjoint : ((Nat.land {h} {w-1}) = 0) := {{ rfl }};
    have join : ((Nat.lor {hi} {lo}) = x) := {{
        have sum : ((Nat.lor {hi} {lo}) = (Nat.add {hi} {lo})) := {{ exact (Blood.Arith.nat_lor_add_of_lt (Nat.div x {w}) {lo} {k} small) }};
        rw [sum]; omega
    }};
    have mask_high : ((Nat.land (Nat.lor {hi} {lo}) {h}) = {hi}) := {{
        exact (Proofs.vproof.select_high {hi} {lo} {h} {w-1} clear low cover disjoint)
    }};
    rw [join] at mask_high;
    have mask_low : ((Nat.land n {w-1}) = (Nat.mod n {w})) := {{ exact (Blood.Arith.nat_land_mask n {k}) }};
    have fit : (Nat.lt (Nat.mod n {w}) {w}) := {{ omega }};
    unfold [Specs.vproof.near{k}.post]; rw [mask_high,mask_low];
    exact (Blood.Arith.nat_lor_add_of_lt (Nat.div x {w}) (Nat.mod n {w}) {k} fit)
}}
'''
(dst/'proofs/numbers.proof').write_text(proof)
