/-
Statement adapter for Erdős Problem 104 (Javilop/erdos-assembly-replays).

It imports the cited proof (ThVerg/erdos-98-101-102-104-588-655-lean, theorem OMA.solution) and proves the formal-conjectures statement from it.
Blocks between FC-VERBATIM or FC-STATEMENT markers are copied from
google-deepmind/formal-conjectures at commit dcd11450e40921211de3b5ab06618ec95a5e7dc1
(Copyright 2025 The Formal Conjectures Authors, Apache License 2.0).
CI fetches those files by that commit and checks the copies (ci/fc_text.py).
-/
import Proofs.Erdos104

open Filter
open scoped EuclideanGeometry

namespace FCAdapter104

open Erdos104

/-- The proposition stated by `Erdos104.erdos_104` in formal-conjectures. Here
`maxUnitCircleCount` is the formal-conjectures constant itself, built from the
formal_conjectures package pinned by the cited repository. -/
def erdos_104_statement : Prop :=
-- FC-STATEMENT-BEGIN FormalConjectures/ErdosProblems/104.lean erdos_104
    (fun n : ℕ => (maxUnitCircleCount n : ℝ)) =o[atTop] (fun n : ℕ => (n : ℝ) ^ 2)
-- FC-STATEMENT-END

/-- The formal-conjectures statement of Erdős Problem 104 holds. -/
theorem fc_erdos_104 : erdos_104_statement :=
  OMA.solution

/-- `OMA.solution` has exactly the type of the formal-conjectures constant. -/
example : type_of% @_root_.Erdos104.erdos_104 := _root_.OMA.solution

end FCAdapter104

#print axioms OMA.solution
#print axioms FCAdapter104.fc_erdos_104
