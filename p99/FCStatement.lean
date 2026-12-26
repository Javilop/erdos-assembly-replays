/-
Statement check for Erdős Problem 99 (Javilop/erdos-assembly-replays), run before the long build.

It imports only the formal-conjectures file that the cited proof (HAClinton/erdos99-lean) is built
against, and shows by `Iff.rfl` that the current formal-conjectures statement, copied below, is
definitionally the type of the pinned constant `Erdos99.erdos_99`.
Blocks between FC-VERBATIM or FC-STATEMENT markers are copied from
google-deepmind/formal-conjectures at commit 685248b9d6c7d694d8f07fa39723ebd7d4c32768 (main on
26 December 2026; Copyright 2026 The Formal Conjectures Authors, Apache License 2.0).
CI fetches that file by that commit and checks the copies (ci/fc_text.py).

The cited proof is built against formal-conjectures 9097e2f9, whose 99.lean writes the binders of
`HasMinDist1` and of the conclusion as `∀ᵉ (p ∈ A) (q ∈ A)` and `∃ᵉ (p ∈ A) (q ∈ A) (r ∈ A)`; the
copies below use the current wording `∀ p ∈ A, ∀ q ∈ A` and `∃ p ∈ A, ∃ q ∈ A, ∃ r ∈ A`.
-/
import FormalConjectures.ErdosProblems.«99»

open Set Metric EuclideanGeometry

namespace FCStatement99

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

/-- The proposition stated by `Erdos99.erdos_99` in formal-conjectures at 685248b9. -/
def statement : Prop :=
-- FC-STATEMENT-BEGIN FormalConjectures/ErdosProblems/99.lean erdos_99
    ∀ᶠ n in Filter.atTop, ∀ A : Finset ℝ²,
      A.card = n → HasMinDist1 A →
      (IsMinOn (fun B: Finset ℝ² => diam (B : Set ℝ²)) {B : Finset ℝ² | B.card = n ∧ HasMinDist1 B} A) →
      ∃ p ∈ A, ∃ q ∈ A, ∃ r ∈ A, FormsEquilateralTriangle p q r
-- FC-STATEMENT-END

/-- The copied statement is the type of the constant the cited proof is built against. -/
theorem statement_iff_pinned : statement ↔ type_of% @_root_.Erdos99.erdos_99 := Iff.rfl

end FCStatement99

#print axioms FCStatement99.statement_iff_pinned
