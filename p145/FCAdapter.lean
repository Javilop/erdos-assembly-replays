/-
Statement adapter for Erdős Problem 145 (Javilop/erdos-assembly-replays).

It imports the cited proof (dumbjack/erdos-145-lean, theorem Erdos145Registry.moments_converge)
and proves the formal-conjectures statement from it.
Blocks between FC-VERBATIM or FC-STATEMENT markers are copied from
google-deepmind/formal-conjectures at commit dcd11450e40921211de3b5ab06618ec95a5e7dc1
(Copyright 2025 The Formal Conjectures Authors, Apache License 2.0).
CI fetches those files by that commit and checks the copies (ci/fc_text.py).
-/
import Solution

namespace FCAdapter145

namespace Nat

-- FC-VERBATIM-BEGIN FormalConjecturesForMathlib/Data/Nat/Squarefree.lean
theorem squarefree_infinite : Set.Infinite { n : ℕ | Squarefree n } :=
  Set.Infinite.mono (s := {n : ℕ | n.Prime}) (fun _ hp ↦ hp.squarefree)
    Nat.infinite_setOfPred_prime
-- FC-VERBATIM-END

end Nat

open Filter
open scoped Topology

-- FC-VERBATIM-BEGIN FormalConjectures/ErdosProblems/145.lean
/-- Let $s_1 < s_2 < \cdots$ be the sequence of squarefree numbers. -/
noncomputable abbrev s (n : ℕ) : ℕ := Nat.nth Squarefree n

/-- Let $A(x)$ denote the set of indices $n$ for which $s_n \leq x$. -/
noncomputable abbrev A (x : ℝ) : Finset ℕ :=
  (Finset.Icc 0 ⌊x⌋₊).preimage s (Nat.nth_injective Nat.squarefree_infinite).injOn
-- FC-VERBATIM-END

/-- The proposition stated by `Erdos145.erdos_145` in formal-conjectures. -/
def erdos_145_statement : Prop :=
-- FC-STATEMENT-BEGIN FormalConjectures/ErdosProblems/145.lean erdos_145
    ∀ α ≥ (0 : ℝ), ∃ β : ℝ,
      atTop.Tendsto (fun x : ℝ ↦ 1 / x * ∑ n ∈ A x, (s (n + 1) - s n : ℝ) ^ α) (𝓝 β)
-- FC-STATEMENT-END

/-- The formal-conjectures statement of Erdős Problem 145 holds. -/
theorem fc_erdos_145 : erdos_145_statement :=
  Erdos145Registry.moments_converge

end FCAdapter145

#print axioms Erdos145Registry.moments_converge
#print axioms FCAdapter145.fc_erdos_145
