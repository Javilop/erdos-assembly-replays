/-
Statement adapter for Erdős Problem 640 (Javilop/erdos-assembly-replays).

It imports the cited proof (shubhamphal/erdos-640, theorem Erdos640.not_erdos_640) and proves the formal-conjectures statement from it.
Blocks between FC-VERBATIM or FC-STATEMENT markers are copied from
google-deepmind/formal-conjectures at commit dcd11450e40921211de3b5ab06618ec95a5e7dc1
(Copyright 2025 The Formal Conjectures Authors, Apache License 2.0).
CI fetches those files by that commit and checks the copies (ci/fc_text.py).
-/
import Erdos640

open SimpleGraph

namespace FCAdapter640

-- FC-VERBATIM-BEGIN FormalConjectures/ErdosProblems/640.lean
/-- An odd cycle whose vertices induce a graph of chromatic number at least `k`. -/
def HasHighChromaticOddCycle {V : Type*} (G : SimpleGraph V) (k : ℕ) : Prop :=
  ∃ v, ∃ p : G.Walk v v, p.IsCycle ∧ Odd p.length ∧
    (k : ℕ∞) ≤ (G.induce {x | x ∈ p.support}).chromaticNumber
-- FC-VERBATIM-END

/-- The proposition stated by `Erdos640.erdos_640` in formal-conjectures. -/
def erdos_640_statement : Prop :=
-- FC-STATEMENT-BEGIN FormalConjectures/ErdosProblems/640.lean erdos_640
    ∀ k : ℕ, 3 ≤ k → ∃ N : ℕ, ∀ n : ℕ, ∀ G : SimpleGraph (Fin n),
      (N : ℕ∞) ≤ G.chromaticNumber → HasHighChromaticOddCycle G k
-- FC-STATEMENT-END

/-- The formal-conjectures statement of Erdős Problem 640 is false. -/
theorem fc_erdos_640_false : ¬ erdos_640_statement :=
  Erdos640.not_erdos_640

end FCAdapter640

#print axioms Erdos640.not_erdos_640
#print axioms Erdos640.erdos_640_iff_eq_three
#print axioms FCAdapter640.fc_erdos_640_false
