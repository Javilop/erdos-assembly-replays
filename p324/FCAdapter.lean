/-
Statement adapter for Erdős Problem 324 (Javilop/erdos-assembly-replays).

It imports the cited proof (max-otc/crx-erdos-324, theorem Erdos324.erdos_324)
and proves the formal-conjectures statement from it.
Blocks between FC-VERBATIM or FC-STATEMENT markers are copied from
google-deepmind/formal-conjectures at commit dcd11450e40921211de3b5ab06618ec95a5e7dc1
(Copyright 2025 The Formal Conjectures Authors, Apache License 2.0).
CI fetches those files by that commit and checks the copies (ci/fc_text.py).
-/
import Solution

open scoped Polynomial

namespace FCAdapter324

/-- The proposition stated by `Erdos324.erdos_324` in formal-conjectures. -/
def erdos_324_statement : Prop :=
-- FC-STATEMENT-BEGIN FormalConjectures/ErdosProblems/324.lean erdos_324
    ∃ f : ℤ[X], {(a, b) : ℕ × ℕ | a < b}.InjOn fun (a, b) => f.eval (a : ℤ) + f.eval (b : ℤ)
-- FC-STATEMENT-END

/-- The formal-conjectures statement of Erdős Problem 324 holds. -/
theorem fc_erdos_324 : erdos_324_statement :=
  Erdos324.erdos_324

end FCAdapter324

#print axioms Erdos324.erdos_324
#print axioms FCAdapter324.fc_erdos_324
