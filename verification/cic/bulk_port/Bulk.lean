import Std.Tactic.BVDecide

set_option maxHeartbeats 3000000
set_option maxRecDepth 8192

def packed (w : BitVec 64) (x : BitVec 8) : BitVec 64 :=
  let a0 := w
  let p0 : BitVec 64 := 0
  let p1 := p0 ^^^ (a0 &&& (0 - (((x.zeroExtend 64) >>> 0) &&& 1)))
  let a1 := ((a0 &&& 0x7f7f7f7f7f7f7f7f) * 2) ^^^ (((a0 >>> 7) &&& 0x0101010101010101) * 27)
  let p2 := p1 ^^^ (a1 &&& (0 - (((x.zeroExtend 64) >>> 1) &&& 1)))
  let a2 := ((a1 &&& 0x7f7f7f7f7f7f7f7f) * 2) ^^^ (((a1 >>> 7) &&& 0x0101010101010101) * 27)
  let p3 := p2 ^^^ (a2 &&& (0 - (((x.zeroExtend 64) >>> 2) &&& 1)))
  let a3 := ((a2 &&& 0x7f7f7f7f7f7f7f7f) * 2) ^^^ (((a2 >>> 7) &&& 0x0101010101010101) * 27)
  let p4 := p3 ^^^ (a3 &&& (0 - (((x.zeroExtend 64) >>> 3) &&& 1)))
  let a4 := ((a3 &&& 0x7f7f7f7f7f7f7f7f) * 2) ^^^ (((a3 >>> 7) &&& 0x0101010101010101) * 27)
  let p5 := p4 ^^^ (a4 &&& (0 - (((x.zeroExtend 64) >>> 4) &&& 1)))
  let a5 := ((a4 &&& 0x7f7f7f7f7f7f7f7f) * 2) ^^^ (((a4 >>> 7) &&& 0x0101010101010101) * 27)
  let p6 := p5 ^^^ (a5 &&& (0 - (((x.zeroExtend 64) >>> 5) &&& 1)))
  let a6 := ((a5 &&& 0x7f7f7f7f7f7f7f7f) * 2) ^^^ (((a5 >>> 7) &&& 0x0101010101010101) * 27)
  let p7 := p6 ^^^ (a6 &&& (0 - (((x.zeroExtend 64) >>> 6) &&& 1)))
  let a7 := ((a6 &&& 0x7f7f7f7f7f7f7f7f) * 2) ^^^ (((a6 >>> 7) &&& 0x0101010101010101) * 27)
  let p8 := p7 ^^^ (a7 &&& (0 - (((x.zeroExtend 64) >>> 7) &&& 1)))

  p8

def rust (a b : BitVec 8) : BitVec 8 :=
  let a0 := a
  let b0 := b
  let p0 : BitVec 8 := 0
  let p1 := p0 ^^^ (a0 &&& (0 - (b0 &&& 1)))
  let hi0 := 0 - (a0 >>> 7)
  let a1 := (a0 <<< 1) ^^^ (0x1b &&& hi0)
  let b1 := b0 >>> 1
  let p2 := p1 ^^^ (a1 &&& (0 - (b1 &&& 1)))
  let hi1 := 0 - (a1 >>> 7)
  let a2 := (a1 <<< 1) ^^^ (0x1b &&& hi1)
  let b2 := b1 >>> 1
  let p3 := p2 ^^^ (a2 &&& (0 - (b2 &&& 1)))
  let hi2 := 0 - (a2 >>> 7)
  let a3 := (a2 <<< 1) ^^^ (0x1b &&& hi2)
  let b3 := b2 >>> 1
  let p4 := p3 ^^^ (a3 &&& (0 - (b3 &&& 1)))
  let hi3 := 0 - (a3 >>> 7)
  let a4 := (a3 <<< 1) ^^^ (0x1b &&& hi3)
  let b4 := b3 >>> 1
  let p5 := p4 ^^^ (a4 &&& (0 - (b4 &&& 1)))
  let hi4 := 0 - (a4 >>> 7)
  let a5 := (a4 <<< 1) ^^^ (0x1b &&& hi4)
  let b5 := b4 >>> 1
  let p6 := p5 ^^^ (a5 &&& (0 - (b5 &&& 1)))
  let hi5 := 0 - (a5 >>> 7)
  let a6 := (a5 <<< 1) ^^^ (0x1b &&& hi5)
  let b6 := b5 >>> 1
  let p7 := p6 ^^^ (a6 &&& (0 - (b6 &&& 1)))
  let hi6 := 0 - (a6 >>> 7)
  let a7 := (a6 <<< 1) ^^^ (0x1b &&& hi6)
  let b7 := b6 >>> 1
  let p8 := p7 ^^^ (a7 &&& (0 - (b7 &&& 1)))

  p8

def lane (w : BitVec 64) (i : Nat) : BitVec 8 := ((w >>> (8*i)) &&& 255).truncate 8

def pack (a b c d e f g h : BitVec 8) : BitVec 64 :=
  a.zeroExtend 64 ||| (b.zeroExtend 64 <<< 8) ||| (c.zeroExtend 64 <<< 16) |||
  (d.zeroExtend 64 <<< 24) ||| (e.zeroExtend 64 <<< 32) ||| (f.zeroExtend 64 <<< 40) |||
  (g.zeroExtend 64 <<< 48) ||| (h.zeroExtend 64 <<< 56)

theorem allLanes (w : BitVec 64) (x : BitVec 8) :
    packed w x = pack
      (rust (lane w 0) x) (rust (lane w 1) x) (rust (lane w 2) x) (rust (lane w 3) x)
      (rust (lane w 4) x) (rust (lane w 5) x) (rust (lane w 6) x) (rust (lane w 7) x) := by
  simp only [packed, pack, rust, lane, Nat.reduceMul]
  bv_decide

theorem packing (a b c d e f g h : BitVec 8) :
    lane (pack a b c d e f g h) 0 = a ∧
    lane (pack a b c d e f g h) 1 = b ∧
    lane (pack a b c d e f g h) 2 = c ∧
    lane (pack a b c d e f g h) 3 = d ∧
    lane (pack a b c d e f g h) 4 = e ∧
    lane (pack a b c d e f g h) 5 = f ∧
    lane (pack a b c d e f g h) 6 = g ∧
    lane (pack a b c d e f g h) 7 = h
    := by
  simp only [lane, pack, Nat.reduceMul]
  bv_decide

#print axioms allLanes
#print axioms packing
