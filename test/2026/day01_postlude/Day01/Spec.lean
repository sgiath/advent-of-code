module
public import Day01.Select
@[expose] public section

/-! The specification helpers of the laws module decide, on integer lists, the properties their
names state, and the first `count` keys of a ranking by frequency satisfy
`frequency_selection?/4`. -/

namespace Day01.Spec
open Lynx Day01.Select
open Elixir.AdventOfCode.Year2026.Day01.LawsTest

/-- The atom an Elixir boolean expression returns. -/
def truth (b : Bool) : Term := if b then .atom "true" else .atom "false"

@[simp] theorem truth_true : truth true = .atom "true" := rfl
@[simp] theorem truth_false : truth false = .atom "false" := rfl

theorem occurrences_count (xs : List Int) (value : Int) :
    «occurrences/2» (ints xs) (.integer value) = .ok (.integer (xs.count value)) := by
  simp only [ints]
  induction xs with
  | nil => simp [«occurrences/2»]
  | cons head tail ih =>
    simp only [List.map_cons, Term.list]
    rw [«occurrences/2»]
    by_cases same : head = value
    · subst same
      simp [ih]
      omega
    · simp [ih, same]

theorem member_mem (xs : List Int) (value : Int) :
    «member?/2» (ints xs) (.integer value) = .ok (truth (decide (value ∈ xs))) := by
  simp only [ints]
  induction xs with
  | nil => simp [«member?/2»]
  | cons head tail ih =>
    simp only [List.map_cons, Term.list]
    rw [«member?/2»]
    by_cases same : head = value
    · subst same
      simp [Lynx.Except.orElse]
    · have other : value ≠ head := Ne.symm same
      cases inTail : decide (value ∈ tail) <;> simp_all [Lynx.Except.orElse, truth]

theorem distinct_nodup (xs : List Int) :
    «distinct?/1» (ints xs) = .ok (truth (decide xs.Nodup)) := by
  simp only [ints]
  induction xs with
  | nil => simp [«distinct?/1»]
  | cons head tail ih =>
    simp only [List.map_cons, Term.list]
    rw [«distinct?/1»]
    cases inTail : decide (head ∈ tail) <;> simp_all [member_mem, truth]

theorem subset_all (xs ys : List Int) :
    «subset?/2» (ints xs) (ints ys) = .ok (truth (decide (∀ x ∈ xs, x ∈ ys))) := by
  simp only [ints]
  induction xs with
  | nil => simp [«subset?/2»]
  | cons head tail ih =>
    simp only [List.map_cons, Term.list]
    rw [«subset?/2»]
    cases inYs : decide (head ∈ ys) <;> simp_all [member_mem, truth, Lynx.Except.andAlso]

theorem length_ints (xs : List Int) : Erlang.erlang.«length/1» (ints xs) = .ok (.integer xs.length) := by
  simp only [ints]
  induction xs with
  | nil => rfl
  | cons head tail ih =>
    simp only [List.map_cons, Term.list]
    simp [Erlang.erlang.«length/1», ih]

/-- The comparison `outranks?/4` makes for a selected value's count against a frequency. -/
def Beats (descending : Bool) (count frequency : Int) : Prop :=
  if descending then frequency ≤ count else count ≤ frequency

instance (descending : Bool) (count frequency : Int) : Decidable (Beats descending count frequency) := by
  unfold Beats; infer_instance

/-- The atom `select/3` and the laws use for an order. -/
abbrev orderAtom (descending : Bool) : Term := .atom (if descending then "desc" else "asc")

theorem outranks_all (descending : Bool) (selected xs : List Int) (frequency : Int) :
    «outranks?/4» (ints selected) (.integer frequency) (ints xs) (orderAtom descending) =
      .ok (truth (decide (∀ value ∈ selected, Beats descending (xs.count value) frequency))) := by
  simp only [ints, orderAtom]
  induction selected with
  | nil => cases descending <;> simp [«outranks?/4»]
  | cons head tail ih =>
    simp only [List.map_cons, Term.list]
    cases descending with
    | false =>
      simp only [Bool.false_eq_true, ite_false] at ih ⊢
      rw [«outranks?/4»]
      by_cases beats : (xs.count head : Int) ≤ frequency <;>
        simp [occurrences_count, Beats, Lynx.Except.andAlso, truth, ih, beats]
    | true =>
      simp only [ite_true] at ih ⊢
      rw [«outranks?/4»]
      by_cases beats : frequency ≤ (xs.count head : Int) <;>
        simp [occurrences_count, Beats, Lynx.Except.andAlso, truth, ih, beats,
          Erlang.erlang.«>=/2_eq»]

theorem dominates_all (descending : Bool) (selected candidates xs : List Int) :
    «dominates?/4» (ints selected) (ints candidates) (ints xs) (orderAtom descending) =
      .ok (truth (decide (∀ candidate ∈ candidates, candidate ∈ selected ∨
        ∀ value ∈ selected, Beats descending (xs.count value) (xs.count candidate)))) := by
  induction candidates with
  | nil => simp [ints, «dominates?/4»]
  | cons head tail ih =>
    simp only [ints, List.map_cons, Term.list] at ih ⊢
    rw [«dominates?/4»]
    have ranked := outranks_all descending selected xs (xs.count head)
    simp only [ints] at ranked
    by_cases chosen : head ∈ selected
    · simp [member_mem, chosen, Lynx.Except.andAlso, Lynx.Except.orElse, ih, truth]
    · by_cases beaten : ∀ value ∈ selected, Beats descending (xs.count value) (xs.count head)
      · simp [member_mem, chosen, occurrences_count, ranked, Lynx.Except.andAlso,
          Lynx.Except.orElse, ih, truth]
        rw [ite_eq_left beaten]
        simp only [and_iff_right beaten]
      · simp [member_mem, chosen, occurrences_count, ranked, Lynx.Except.andAlso,
          Lynx.Except.orElse, truth]
        rw [ite_eq_right beaten]
        simp only [beaten, false_and, ite_false]

/-- The first `count` keys of a ranking of the distinct integers of `xs` by frequency are a valid
frequency selection. -/
theorem selection_valid (descending : Bool) (xs ranking : List Int) (count : Nat)
    (nodup : ranking.Nodup) (members : ∀ key, key ∈ ranking ↔ key ∈ xs)
    (ordered : ranking.Pairwise (Outranks descending xs)) :
    «frequency_selection?/4» (ints xs) (ints (ranking.take count)) (.integer count)
      (orderAtom descending) = .ok (.atom "true") := by
  have distinct : (ranking.take count).Nodup := nodup.sublist (List.take_sublist _ _)
  have included : ∀ key ∈ ranking.take count, key ∈ xs :=
    fun key member => (members key).mp (List.mem_of_mem_take member)
  have beaten : ∀ candidate ∈ xs, candidate ∈ ranking.take count ∨
      ∀ value ∈ ranking.take count, Beats descending (xs.count value) (xs.count candidate) := by
    intro candidate member
    by_cases chosen : candidate ∈ ranking.take count
    · exact Or.inl chosen
    · refine Or.inr fun value selected => ?_
      have split := List.take_append_drop count ranking
      have left : candidate ∈ ranking.drop count := by
        have ranked := (members candidate).mpr member
        rw [← split] at ranked
        rcases List.mem_append.mp ranked with taken | dropped
        · exact absurd taken chosen
        · exact dropped
      rw [← split] at ordered
      have outranks := List.pairwise_append.mp ordered |>.2.2 value selected candidate left
      cases descending <;> simpa [Outranks, Beats] using outranks
  have short : min count ranking.length ≤ count := Nat.min_le_left _ _
  have distinctTrue := decide_eq_true distinct
  have includedTrue : decide (∀ key ∈ ranking.take count, key ∈ xs) = true := decide_eq_true included
  have beatenTrue := decide_eq_true beaten
  by_cases full : (ranking.take count).length = count
  · simp [«frequency_selection?/4», distinct_nodup, subset_all, length_ints, dominates_all,
      Lynx.Except.andAlso, Lynx.Except.orElse, distinctTrue, includedTrue, full, beatenTrue, truth]
  · have whole : ranking.take count = ranking := by
      apply List.take_of_length_le
      simp [List.length_take] at full
      omega
    have covered : ∀ key ∈ xs, key ∈ ranking.take count := by
      rw [whole]; exact fun key member => (members key).mpr member
    have coveredTrue : decide (∀ key ∈ xs, key ∈ ranking.take count) = true := decide_eq_true covered
    simp [«frequency_selection?/4», distinct_nodup, subset_all, length_ints, dominates_all,
      Lynx.Except.andAlso, Lynx.Except.orElse, distinctTrue, includedTrue, beatenTrue,
      coveredTrue, truth, short]
    by_cases sized : ((min count ranking.length : Nat) : Int) = count <;> simp [sized]

end Day01.Spec
