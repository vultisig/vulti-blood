import Std

-- The 64-bit complement of a low k-bit mask clears those k bits.
theorem aligned (x k : Nat) (hx : x < 2^64) (hk : k ≤ 64) :
    x &&& (2^64 - 2^k) = x / 2^k * 2^k := by
  have pow : 2^64 = 2^(64-k) * 2^k := by rw [← Nat.pow_add, Nat.sub_add_cancel hk]
  have fields : 2^64 - 2^k = (2^(64-k)-1) * 2^k := by
    rw [Nat.sub_mul, Nat.one_mul, ← pow]
  have nonzero : 0 < 2^k := by exact Nat.pow_pos (by decide)
  have below : x / 2^k < 2^(64-k) := by
    apply (Nat.div_lt_iff_lt_mul nonzero).mpr
    rw [← pow]
    exact hx
  have lo : (x &&& (2^64 - 2^k)) % 2^k = 0 := by
    rw [Nat.and_mod_two_pow, fields, Nat.mul_mod_left, Nat.and_zero]
  have hi : (x &&& (2^64 - 2^k)) / 2^k = x / 2^k := by
    rw [Nat.and_div_two_pow, fields, Nat.mul_div_cancel _ nonzero]
    exact Nat.and_two_pow_sub_one_of_lt_two_pow below
  have parts := Nat.mod_add_div (x &&& (2^64 - 2^k)) (2^k)
  rw [lo, Nat.zero_add, hi, Nat.mul_comm] at parts
  exact parts.symm

theorem recombine (expected number k : Nat) (he : expected < 2^64) (hk : k ≤ 64) :
    ((expected &&& (2^64 - 2^k)) ||| (number % 2^k)) =
    (expected / 2^k) * 2^k + number % 2^k := by
  rw [aligned expected k he hk, Nat.mul_comm]
  exact (Nat.two_pow_add_eq_or_of_lt (Nat.mod_lt number (Nat.pow_pos (by decide))) _).symm

#print axioms recombine

-- Same bounded unsigned operators as the wire decoder, before the RFC
-- adjustment. The encoder supplies the low k bits of the packet number.
def wireNear (expected number : UInt64) (k : Nat) : UInt64 :=
  let window := (1 : UInt64) <<< UInt64.ofNat k
  (expected &&& ~~~(window - 1)) ||| (number &&& (window - 1))

theorem wireNear_eq (expected number : UInt64) (k : Nat)
    (width : k = 8 ∨ k = 16 ∨ k = 24 ∨ k = 32) :
    (wireNear expected number k).toNat =
      expected.toNat / 2^k * 2^k + number.toNat % 2^k := by
  have bound : k ≤ 64 := by omega
  have high : (~~~(((1 : UInt64) <<< UInt64.ofNat k) - 1)).toNat = 2^64 - 2^k := by
    rcases width with rfl | rfl | rfl | rfl <;> decide
  have low : (((1 : UInt64) <<< UInt64.ofNat k) - 1).toNat = 2^k - 1 := by
    rcases width with rfl | rfl | rfl | rfl <;> decide
  unfold wireNear
  rw [UInt64.toNat_or, UInt64.toNat_and, UInt64.toNat_and, high, low,
      Nat.and_two_pow_sub_one_eq_mod]
  exact recombine _ _ _ expected.toNat_lt bound

#print axioms wireNear_eq
