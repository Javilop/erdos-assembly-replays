/-
Statement adapter for Erdős Problem 642 (Javilop/erdos-assembly-replays).

It imports the cited proof (shubhamphal/erdos-642, theorem Erdos642.not_erdos_642) and proves the formal-conjectures statement from it.
Blocks between FC-VERBATIM or FC-STATEMENT markers are copied from
google-deepmind/formal-conjectures at commit dcd11450e40921211de3b5ab06618ec95a5e7dc1
(Copyright 2025 The Formal Conjectures Authors, Apache License 2.0).
CI fetches those files by that commit and checks the copies (ci/fc_text.py).
-/
import Erdos642

open Filter

namespace FCAdapter642

-- FC-VERBATIM-BEGIN FormalConjectures/ErdosProblems/642.lean
/-- Every cycle of the graph `G` has more vertices than chords.

A cycle is a closed walk `c` with `c.IsCycle`. It has `c.length` vertices. A chord of `c` is an
edge of `G` between two vertices of `c` that is not an edge of `c`
(`SimpleGraph.Walk.IsChord`). -/
def CyclesHaveMoreVerticesThanChords {V : Type*} (G : SimpleGraph V) : Prop :=
  ∀ (v : V) (c : G.Walk v v), c.IsCycle → {e : Sym2 V | c.IsChord e}.ncard < c.length

open scoped Classical in
/-- The maximal number $f(n)$ of edges of a graph on `n` vertices in which every cycle has more
vertices than chords. There are finitely many graphs on `Fin n`, so the supremum is a maximum. -/
noncomputable def maxEdges (n : ℕ) : ℕ :=
  (Finset.univ.filter fun G : SimpleGraph (Fin n) => CyclesHaveMoreVerticesThanChords G).sup
    fun G => G.edgeSet.ncard
-- FC-VERBATIM-END

/-- The proposition stated by `Erdos642.erdos_642` in formal-conjectures. -/
def erdos_642_statement : Prop :=
-- FC-STATEMENT-BEGIN FormalConjectures/ErdosProblems/642.lean erdos_642
    (fun n : ℕ => (maxEdges n : ℝ)) =O[atTop] (fun n : ℕ => (n : ℝ))
-- FC-STATEMENT-END

/-- The formal-conjectures statement of Erdős Problem 642 is false. -/
theorem fc_erdos_642_false : ¬ erdos_642_statement :=
  Erdos642.not_erdos_642

end FCAdapter642

#print axioms Erdos642.not_erdos_642
#print axioms Erdos642.tendsto_maxEdges_div_atTop
#print axioms FCAdapter642.fc_erdos_642_false
