/-
Statement adapter for Erdős Problem 886 (Javilop/erdos-assembly-replays).

It imports the cited proof (max-otc/crx-erdos-886, theorem Erdos886.erdos_886)
and proves the formal-conjectures statement from it.
Blocks between FC-VERBATIM or FC-STATEMENT markers are copied from
google-deepmind/formal-conjectures at commit dcd11450e40921211de3b5ab06618ec95a5e7dc1
(Copyright 2025 The Formal Conjectures Authors, Apache License 2.0).
CI fetches those files by that commit and checks the copies (ci/fc_text.py).
-/
import Solution

open Nat Filter

namespace FCAdapter886

-- FC-VERBATIM-BEGIN FormalConjectures/ErdosProblems/886.lean
/--
The set of divisors of $n$ in the interval $(n^{1/2}, n^{1/2} + n^{1/2-\epsilon})$.
-/
noncomputable def Erdos886Divisors (n : ℕ) (ε : ℝ) (C : ℝ) : Finset ℕ :=
  (divisors n).filter (fun d =>
    (n : ℝ) ^ (1/2 : ℝ) < d ∧ (d : ℝ) < (n : ℝ) ^ (1/2 : ℝ) + C * (n : ℝ) ^ (1/2 - ε))
-- FC-VERBATIM-END

/-- The proposition stated by `Erdos886.erdos_886` in formal-conjectures. -/
def erdos_886_statement : Prop :=
-- FC-STATEMENT-BEGIN FormalConjectures/ErdosProblems/886.lean erdos_886
    ∀ ε > 0, ∃ K : ℕ, ∀ᶠ n in atTop, (Erdos886Divisors n ε 1).card ≤ K
-- FC-STATEMENT-END

/-- The formal-conjectures statement of Erdős Problem 886 holds. -/
theorem fc_erdos_886 : erdos_886_statement :=
  Erdos886.erdos_886

end FCAdapter886

#print axioms Erdos886.erdos_886
#print axioms FCAdapter886.fc_erdos_886
