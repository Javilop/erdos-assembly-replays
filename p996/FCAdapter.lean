/-
Statement adapter for Erdős Problem 996 (Javilop/erdos-assembly-replays).

It imports the cited proof (miraleung/formal-conjectures-proofs, directory erdos-996, theorem Erdos996.erdos_996) and proves the formal-conjectures statement from it.
Blocks between FC-VERBATIM or FC-STATEMENT markers are copied from
google-deepmind/formal-conjectures at commit dcd11450e40921211de3b5ab06618ec95a5e7dc1
(Copyright 2025 The Formal Conjectures Authors, Apache License 2.0).
CI fetches those files by that commit and checks the copies (ci/fc_text.py).
-/
import Erdos996
import Solution

open MeasureTheory AddCircle Filter Topology Asymptotics Finset Real

namespace FCAdapter996

-- FC-VERBATIM-BEGIN FormalConjecturesForMathlib/NumberTheory/Lacunary.lean
/-- Say a sequence is lacunary if there exists some $\lambda > 1$ such that
$a_{n+1}/a_n > \lambda$ for all sufficiently large $n$. -/
def IsLacunary (n : ℕ → ℕ) : Prop := ∃ c > (1 : ℝ), ∀ᶠ k in atTop, c * n k < n (k + 1)
-- FC-VERBATIM-END

-- FC-VERBATIM-BEGIN FormalConjectures/ErdosProblems/996.lean
noncomputable def fourierPartial {T : ℝ} [hT : Fact (0 < T)] (f : Lp ℂ 2 (@haarAddCircle T hT))
    (k : ℕ) : AddCircle T → ℂ :=
  fun x => ∑ i ∈ Icc (-k : ℤ) k, fourierCoeff f i • fourier i x
-- FC-VERBATIM-END

/-- The proposition stated by `Erdos996.erdos_996` in formal-conjectures. -/
def erdos_996_statement : Prop :=
-- FC-STATEMENT-BEGIN FormalConjectures/ErdosProblems/996.lean erdos_996
    ∃ (C : ℝ), 0 < C ∧ ∀ (f : Lp ℂ 2 (haarAddCircle (T := 1))) (n : ℕ → ℕ),
    IsLacunary n →
    (fun k => (eLpNorm (⇑f - fourierPartial f k) 2 (haarAddCircle (T := 1))).toReal) =O[atTop]
    (fun k => 1 / (log (log (log k))) ^ C)
    →
    ∀ᵐ x, Tendsto (fun N => (∑ k ∈ .range N, f (n k • x)) / N) atTop
    (𝓝 (∫ t, f t ∂haarAddCircle))
-- FC-STATEMENT-END

/-- The formal-conjectures statement of Erdős Problem 996 is false. -/
theorem fc_erdos_996_false : ¬ erdos_996_statement :=
  Erdos996.erdos_996

end FCAdapter996

#print axioms Erdos996.erdos_996
#print axioms FCAdapter996.fc_erdos_996_false
