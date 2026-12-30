from pathlib import Path
import sys,shutil
src,out=map(Path,sys.argv[1:])
pkg=out/'apps/vproof'
(pkg/'specs').mkdir(parents=True,exist_ok=True)
shutil.copyfile(Path(__file__).resolve().parent.parent/'time/package.blood',pkg/'package.blood')
text=(src/'blood/pairing/pairing.blood').read_text()
i=text.index('fn is_white_space(')
(pkg/'body.blood').write_text('namespace vproof\n'+text[i:text.index('\n}',i)+2]+'\n')
(pkg/'specs/pair_spec.blood').write_text('''namespace vproof
priv fn spaces(c: u32, ret: bool) -> bool {
    if ret {
        (c > 8 && c < 14) || c == 32 || c == 133 || c == 160 || c == 5760 ||
        (c > 8191 && c < 8203) || c == 8232 || c == 8233 || c == 8239 || c == 8287 || c == 12288
    } else {
        (c <= 8 || c >= 14) && c != 32 && c != 133 && c != 160 && c != 5760 &&
        (c <= 8191 || c >= 8203) && c != 8232 && c != 8233 && c != 8239 && c != 8287 && c != 12288
    }
}
@derive(Copy)
@verify.Contract(target: is_white_space, post: spaces, total: true)
priv struct SpaceSpec {}
''')
# The two rejection paths require explicit conversion from Nat.beq false.
proofs=pkg/'proofs'
proofs.mkdir(exist_ok=True)
def branches(index):
    expr='right; omega'
    for bb,n in [(9,32),(11,133),(13,160),(15,5760),(25,8232),(27,8233),(29,8239),(31,8287),(33,12288)]:
        if bb==25:
            side='right' if index==44 else 'left'
            expr=f'split {{ {expr}; {side}; omega }}'
        expr=f'split {{ {expr}; exact (Blood.Arith.nat_ne_of_beq_false c {n} br_bb{bb}_f) }}'
    return f'goal vproof.is_white_space.returns_{index} {{ intro c; intros; unfold [Specs.vproof.is_white_space.post]; right; split {{ auto; {expr} }} }}'
(proofs/'pair.proof').write_text('\n'.join(map(branches,[44,51]))+'\n')
