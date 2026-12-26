/-
Statement adapter for Erdős Problem 713, part (i) (Javilop/erdos-assembly-replays).

It imports the cited proof (epoch-research/LeanOpenProblems-results, theorem
Erdos713.erdos_713.parts.i.disproof) and proves the negation of the formal-conjectures statement from it.
Blocks between FC-VERBATIM or FC-STATEMENT markers are copied from
google-deepmind/formal-conjectures at commit dcd11450e40921211de3b5ab06618ec95a5e7dc1
(Copyright 2026 The Formal Conjectures Authors, Apache License 2.0).
CI fetches those files by that commit and checks the copies (ci/fc_text.py).
-/
import Submission.Spec

open Filter SimpleGraph

namespace FCAdapter713i

open scoped Classical in
/-- The proposition stated by `Erdos713.erdos_713.parts.i` in formal-conjectures. -/
def erdos_713_i_statement : Prop :=
-- FC-STATEMENT-BEGIN FormalConjectures/ErdosProblems/713.lean erdos_713.parts.i
    ∀ (q : ℕ) (G : SimpleGraph (Fin q)), G.IsBipartite → 2 ≤ G.edgeFinset.card →
      ∃ α c : ℝ, α ∈ Set.Ico 1 2 ∧ 0 < c ∧
        Asymptotics.IsEquivalent atTop
          (fun n : ℕ => (extremalNumber n G : ℝ))
          (fun n : ℕ => c * (n : ℝ) ^ α)
-- FC-STATEMENT-END

/-- The formal-conjectures statement of Erdős Problem 713 (i) is false. -/
theorem fc_erdos_713_i_false : ¬ erdos_713_i_statement :=
  Erdos713.erdos_713.parts.i.disproof

end FCAdapter713i

#print axioms Erdos713.erdos_713.parts.i.disproof
#print axioms FCAdapter713i.fc_erdos_713_i_false
