/-
Statement adapter for Erdős Problem 99 (Javilop/erdos-assembly-replays).

It imports the cited proof (HAClinton/erdos99-lean, E99Hoop/Final.lean, theorem
E99Hoop.erdos_99_final, by Hunter Clinton) and proves the formal-conjectures statement from it.
Blocks between FC-VERBATIM or FC-STATEMENT markers are copied from
google-deepmind/formal-conjectures at commit 685248b9d6c7d694d8f07fa39723ebd7d4c32768 (main on
26 December 2026; Copyright 2026 The Formal Conjectures Authors, Apache License 2.0).
CI fetches that file by that commit and checks the copies (ci/fc_text.py).

The cited proof is built against formal-conjectures 9097e2f9, whose 99.lean writes the binders of
`HasMinDist1` and of the conclusion as `∀ᵉ (p ∈ A) (q ∈ A)` and `∃ᵉ (p ∈ A) (q ∈ A) (r ∈ A)`; the
copies below use the current wording `∀ p ∈ A, ∀ q ∈ A` and `∃ p ∈ A, ∃ q ∈ A, ∃ r ∈ A`.
The single-term proof checks that they agree with the 9097e2f9 constants.
-/
import E99Hoop.Final

open Set Metric EuclideanGeometry

namespace FCAdapter99

-- FC-VERBATIM-BEGIN FormalConjectures/ErdosProblems/99.lean
/-- A set has minimum distance $1$ if all pairwise distances are at least $1$,
and the minimum is achieved. -/
def HasMinDist1 (A : Finset ℝ²) : Prop :=
  (∀ p ∈ A, ∀ q ∈ A, p ≠ q → dist p q ≥ 1) ∧
  (∃ p ∈ A, ∃ q ∈ A, dist p q = 1)

/-- Three points form an equilateral triangle of side length 1. -/
def FormsEquilateralTriangle (p q r : ℝ²) : Prop :=
  dist p q = 1 ∧ dist q r = 1 ∧ dist p r = 1
-- FC-VERBATIM-END

/-- The formal-conjectures statement of Erdős Problem 99 holds. -/
theorem fc_erdos_99 :
-- FC-STATEMENT-BEGIN FormalConjectures/ErdosProblems/99.lean erdos_99
    ∀ᶠ n in Filter.atTop, ∀ A : Finset ℝ²,
      A.card = n → HasMinDist1 A →
      (IsMinOn (fun B: Finset ℝ² => diam (B : Set ℝ²)) {B : Finset ℝ² | B.card = n ∧ HasMinDist1 B} A) →
      ∃ p ∈ A, ∃ q ∈ A, ∃ r ∈ A, FormsEquilateralTriangle p q r
-- FC-STATEMENT-END
    := E99Hoop.erdos_99_final

/-- `E99Hoop.erdos_99_final` has exactly the type of the formal-conjectures constant it was built
against. -/
example : type_of% @_root_.Erdos99.erdos_99 := _root_.E99Hoop.erdos_99_final

end FCAdapter99

#check @E99Hoop.erdos_99_final
#print axioms E99Hoop.erdos_99_final
#print axioms FCAdapter99.fc_erdos_99
