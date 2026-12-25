/-
Statement adapter for Erdős Problem 885 (Javilop/erdos-assembly-replays).

It imports the cited proof (max-otc/crx-erdos-885, theorem Erdos885.not_erdos_885)
and proves the formal-conjectures statement from it.
Blocks between FC-VERBATIM or FC-STATEMENT markers are copied from
google-deepmind/formal-conjectures at commit dcd11450e40921211de3b5ab06618ec95a5e7dc1
(Copyright 2025 The Formal Conjectures Authors, Apache License 2.0).
CI fetches those files by that commit and checks the copies (ci/fc_text.py).
-/
import Solution

open Nat Set Finset

namespace FCAdapter885

-- FC-VERBATIM-BEGIN FormalConjectures/ErdosProblems/885.lean
/--
For integer $n \geq 1$ we define the factor difference set of $n$ by
$D(n) = \{|a-b| : n=ab\}$.
-/
def factorDifferenceSet (n : ℕ) : Set ℕ :=
  {d | ∃ a b : ℕ, n = a * b ∧ (d : ℤ) = |(a : ℤ) - b|}
-- FC-VERBATIM-END

/-- The proposition stated by `Erdos885.erdos_885` in formal-conjectures. -/
def erdos_885_statement : Prop :=
-- FC-STATEMENT-BEGIN FormalConjectures/ErdosProblems/885.lean erdos_885
    ∀ k ≥ 1,
    ∃ Ns : Finset ℕ,
      (∀ n ∈ Ns, 1 ≤ n) ∧
      Ns.card = k ∧
      (⋂ n ∈ Ns, factorDifferenceSet n).ncard ≥ k
-- FC-STATEMENT-END

/-- The formal-conjectures statement of Erdős Problem 885 is false. -/
theorem fc_erdos_885_false : ¬ erdos_885_statement :=
  Erdos885.not_erdos_885

end FCAdapter885

#print axioms Erdos885.not_erdos_885
#print axioms FCAdapter885.fc_erdos_885_false
