/-
Statement adapter for Erdős Problem 602 (Javilop/erdos-assembly-replays).

It imports the cited proof (lefttosolve2/open-math-agents, proofs/Erdos602.erdos_602.lean, theorem
OMA.solution) and proves the formal-conjectures statement from it.
Blocks between FC-VERBATIM or FC-STATEMENT markers are copied from
google-deepmind/formal-conjectures at commit dcd11450e40921211de3b5ab06618ec95a5e7dc1
(Copyright 2025 The Formal Conjectures Authors, Apache License 2.0).
CI fetches those files by that commit and checks the copies (ci/fc_text.py).

The proof is built against formal-conjectures 9097e2f9, whose 602.lean differs from the one at
dcd11450 only in the proofs of two variants. The copied definitions and statement below come from
dcd11450, and the single-term proof checks that they agree with the 9097e2f9 constants.
-/
import OMAProof.Erdos602

open Set

namespace FCAdapter602

-- FC-VERBATIM-BEGIN FormalConjectures/ErdosProblems/602.lean
/-- A set `A ⊆ α` is **monochromatic** under a 2-colouring `f : α → Fin 2`
if all elements of `A` receive the same colour. -/
def IsMonochromatic {α : Type*} (f : α → Fin 2) (A : Set α) : Prop :=
  ∀ x ∈ A, ∀ y ∈ A, f x = f y

/-- A family `(A_i)_{i ∈ I}` of subsets of `α` has **Property B** if there exists
a 2-colouring `f : α → Fin 2` such that no `A_i` is monochromatic. -/
def HasPropertyB {α : Type*} (I : Type*) (A : I → Set α) : Prop :=
  ∃ f : α → Fin 2, ∀ i, ¬IsMonochromatic f (A i)
-- FC-VERBATIM-END

/-- The formal-conjectures statement of Erdős Problem 602 holds. -/
theorem fc_erdos_602 :
-- FC-STATEMENT-BEGIN FormalConjectures/ErdosProblems/602.lean erdos_602
    ∀ {α : Type*} {I : Type*} (A : I → Set α),
      (∀ i, (A i).Countable ∧ (A i).Infinite) →
      (∀ i j, i ≠ j → (A i ∩ A j).Finite) →
      (∀ i j, i ≠ j → Set.ncard (A i ∩ A j) ≠ 1) →
      HasPropertyB I A
-- FC-STATEMENT-END
    := OMA.solution

/-- `OMA.solution` has exactly the type of the formal-conjectures constant it was built against. -/
example : type_of% @_root_.Erdos602.erdos_602 := _root_.OMA.solution

end FCAdapter602

#print axioms OMA.solution
#print axioms FCAdapter602.fc_erdos_602
