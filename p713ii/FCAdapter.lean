/-
Statement adapter for Erdős Problem 713, part (ii) (Javilop/erdos-assembly-replays).

It imports the cited proof (Boyuan98/beyond-the-rational-scale, theorem
Turaudit.Exact.not_erdos_713_ii) and proves the negation of the formal-conjectures statement from it.
Blocks between FC-VERBATIM or FC-STATEMENT markers are copied from
google-deepmind/formal-conjectures at commit dcd11450e40921211de3b5ab06618ec95a5e7dc1
(Copyright 2026 The Formal Conjectures Authors, Apache License 2.0).
CI fetches those files by that commit and checks the copies (ci/fc_text.py).

The statement uses only Mathlib names (`extremalNumber`, `IsBipartite`, `edgeFinset`,
`Asymptotics.IsEquivalent`). The cited project builds against the same Mathlib commit (fc4f59e5)
and Lean release (v4.36.0) as formal-conjectures at that commit, so each name denotes the same
constant here as in formal-conjectures.
-/
import Exact.Erdos713

open Filter SimpleGraph

namespace FCAdapter713ii

open scoped Classical in
/-- The proposition stated by `Erdos713.erdos_713.parts.ii` in formal-conjectures. -/
def erdos_713_ii_statement : Prop :=
-- FC-STATEMENT-BEGIN FormalConjectures/ErdosProblems/713.lean erdos_713.parts.ii
    ∀ (q : ℕ) (G : SimpleGraph (Fin q)), G.IsBipartite → 2 ≤ G.edgeFinset.card →
      ∀ α c : ℝ, α ∈ Set.Ico 1 2 → 0 < c →
        Asymptotics.IsEquivalent atTop
          (fun n : ℕ => (extremalNumber n G : ℝ))
          (fun n : ℕ => c * (n : ℝ) ^ α) →
        α ∈ Set.range ((↑) : ℚ → ℝ)
-- FC-STATEMENT-END

/-- The formal-conjectures statement of Erdős Problem 713 (ii) is false. -/
theorem fc_erdos_713_ii_false : ¬ erdos_713_ii_statement :=
  Turaudit.Exact.not_erdos_713_ii

end FCAdapter713ii

#print axioms Turaudit.Exact.not_erdos_713_ii
#print axioms Turaudit.Exact.one
#print axioms FCAdapter713ii.fc_erdos_713_ii_false
