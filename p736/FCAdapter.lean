/-
Statement adapter for Erdős Problem 736 (Javilop/erdos-assembly-replays).

It imports the cited proof (Ghuffy1/erdos736-jsp, theorem Erdos736.erdos_736) and proves from it
the negation of the statement below. formal-conjectures has no file for this problem, so the
statement is written here from the problem at erdosproblems.com/736 (Erdős 1981, Taylor's
question at ℵ₁): given a graph G of chromatic number ℵ₁ and any cardinal m, is there a graph of
chromatic number m all of whose finite subgraphs are subgraphs of G?

* A graph on any type `V` is a `SimpleGraph V`; every cardinal `m` of the same universe is allowed.
* The chromatic number of a graph is the least cardinality of a type of colours that admits a
  proper colouring (`chromaticCard`; `chromaticCard_le_iff` below characterises it).
* "Every finite subgraph of `H` is a subgraph of `G`": every finite graph with an injective
  edge-preserving map into `H` has one into `G` (subgraphs need not be induced).

The single-term proofs check that these definitions agree definitionally with the authors'.
-/
import Erdos736

open SimpleGraph Cardinal

universe u

namespace FCAdapter736

/-- The chromatic number of `G` as a cardinal: the least `#C` such that `G` has a proper
colouring with colours in `C`. -/
noncomputable def chromaticCard {V : Type u} (G : SimpleGraph V) : Cardinal.{u} :=
  sInf {κ | ∃ C : Type u, #C = κ ∧ Nonempty (G.Coloring C)}

/-- `chromaticCard G ≤ κ` exactly when `G` has a proper colouring with `κ` colours. -/
theorem chromaticCard_le_iff {V : Type u} (G : SimpleGraph V) (κ : Cardinal.{u}) :
    chromaticCard G ≤ κ ↔ Nonempty (G.Coloring κ.out) :=
  Erdos736.chromaticCardinal_le_iff G κ

/-- Erdős Problem 736 (Taylor's question), as checked here. -/
def erdos_736_statement : Prop :=
  ∀ (V : Type u) (G : SimpleGraph V), chromaticCard G = ℵ₁ →
    ∀ m : Cardinal.{u}, ∃ (W : Type u) (H : SimpleGraph W), chromaticCard H = m ∧
      ∀ (U : Type u) [Fintype U] (F : SimpleGraph U),
        (∃ e : U → W, Function.Injective e ∧ ∀ a b, F.Adj a b → H.Adj (e a) (e b)) →
        ∃ e : U → V, Function.Injective e ∧ ∀ a b, F.Adj a b → G.Adj (e a) (e b)

/-- The statement is false. -/
theorem fc_erdos_736_false : ¬ erdos_736_statement.{u} :=
  Erdos736.erdos_736

end FCAdapter736

#print axioms Erdos736.erdos_736
#print axioms Erdos736.full_solution
#print axioms FCAdapter736.fc_erdos_736_false
#print axioms FCAdapter736.chromaticCard_le_iff
