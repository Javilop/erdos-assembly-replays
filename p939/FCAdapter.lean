/-
Statement adapter for Erdős Problem 939 (Javilop/erdos-assembly-replays).

It imports the cited proof (dumbjack/erdos-939-lean, theorem
JSP000780.R31Closure.not_forall_erdos939_nonempty) and proves the negation of the
formal-conjectures statement from it.
Blocks between FC-VERBATIM or FC-STATEMENT markers are copied from
google-deepmind/formal-conjectures at commit dcd11450e40921211de3b5ab06618ec95a5e7dc1
(Copyright 2025 The Formal Conjectures Authors, Apache License 2.0).
CI fetches those files by that commit and checks the copies (ci/fc_text.py).

`Nat.Full` and `Finset.Coprime` below are the constants compiled from the authors' copies of
FormalConjecturesForMathlib/Data/Nat/Full.lean and FormalConjecturesForMathlib/Data/Nat/Prime/Finset.lean.
CI checks that both copies are byte-identical to the files at that commit.
-/
import R31Closure

open Nat

namespace FCAdapter939

-- FC-VERBATIM-BEGIN FormalConjectures/ErdosProblems/939.lean
/--
A set `S` belongs to `Erdos939Sums r` if it meets the following criteria:
- The elements are positive. `0` has no prime factors, so it is vacuously `r`-powerful, and
  the source means positive integers.
- The size of the set is `$|S| = r - 2$`.
- The elements of the set are coprime (their greatest common divisor is 1).
- Every element in `S` is an `$r$-powerful` number.
- The sum of the elements in `S`, i.e., `$\sum_{s \in S} s$`, is also an `$r$-powerful` number.

The summands are taken to be distinct (`S` is a `Finset`). The source does not say whether
repeated summands are allowed; all known examples and constructions use distinct summands.
-/
def Erdos939Sums (r : ℕ) :=
    {S : Finset ℕ | S.card = r - 2 ∧ S.Coprime ∧ r.Full (∑ s ∈ S, s) ∧
      ∀ s ∈ S, 0 < s ∧ r.Full s}
-- FC-VERBATIM-END

/-- The proposition stated by `Erdos939.erdos_939` in formal-conjectures. -/
def erdos_939_statement : Prop :=
-- FC-STATEMENT-BEGIN FormalConjectures/ErdosProblems/939.lean erdos_939
    ∀ r ≥ 4, (Erdos939Sums r).Nonempty
-- FC-STATEMENT-END

/-- The formal-conjectures statement of Erdős Problem 939 is false (it fails at r = 4). -/
theorem fc_erdos_939_false : ¬ erdos_939_statement :=
  JSP000780.R31Closure.not_forall_erdos939_nonempty

end FCAdapter939

#print axioms JSP000780.R31Closure.not_forall_erdos939_nonempty
#print axioms JSP000780.R31Closure.jsp000780_all_four_targets
#print axioms FCAdapter939.fc_erdos_939_false
