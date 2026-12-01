module
public import Erlang.program
@[expose] public section

/-! `Enum.frequencies/1` on a list of integers builds a map whose visible bindings are the distinct
integers of the list, each with its number of occurrences. -/

namespace Day01.Frequencies
open Lynx

/-- The bindings of a partial frequency map after counting `xs`. -/
def Counts (xs : List Int) (entries : List (Term × Term)) : Prop :=
  (∀ entry ∈ entries, ∃ key count : Int, entry = (.integer key, .integer count)) ∧
  ∀ key : Int, Term.mapLookup entries (.integer key) =
    if xs.count key = 0 then none else some (.integer (xs.count key))

theorem lookup_cons (key other : Int) (value : Term) (entries : List (Term × Term)) :
    Term.mapLookup ((.integer other, value) :: entries) (.integer key) =
      if key = other then some value else Term.mapLookup entries (.integer key) := by
  by_cases same : key = other <;> simp [Term.mapLookup, same]

/-- One step of the reducer `Enum.frequencies/1` folds over the list. -/
theorem step (xs : List Int) (x : Int) (entries : List (Term × Term)) (counts : Counts xs entries) :
    ∃ next, Elixir.Enum.«-frequencies/1-fun-0-/2» (.integer x) (.map entries) = .ok (.map next) ∧
      Counts (xs ++ [x]) next := by
  have found := counts.2 x
  by_cases seen : xs.count x = 0
  · refine ⟨(.integer x, .integer 1) :: entries, ?_, ?_⟩
    · have miss : Term.mapLookup entries (.integer x) = none := by simp [found, seen]
      simp [Elixir.Enum.«-frequencies/1-fun-0-/2», Term.getMapKeys_single, miss, Erlang.maps.«put/3»]
    · refine ⟨fun entry member => ?_, fun key => ?_⟩
      · rcases List.mem_cons.mp member with rfl | member
        · exact ⟨x, 1, rfl⟩
        · exact counts.1 entry member
      · by_cases same : key = x
        · subst same
          simp [lookup_cons, List.count_append, seen]
        · simp [lookup_cons, same, counts.2 key, List.count_append,
            Ne.symm same]
  · refine ⟨(.integer x, .integer (xs.count x + 1)) :: entries, ?_, ?_⟩
    · have hit : Term.mapLookup entries (.integer x) = some (.integer (xs.count x)) := by
        simp [found, seen]
      have present : ∃ value, (Term.integer x, value) ∈ entries := by
        simp only [Term.mapLookup, Option.map_eq_some_iff] at hit
        obtain ⟨entry, findEq, _⟩ := hit
        have member := List.mem_of_find?_eq_some findEq
        have matched := List.find?_some findEq
        obtain ⟨k, c, rfl⟩ := counts.1 _ member
        simp at matched
        exact ⟨_, by simpa [matched] using member⟩
      simp [Elixir.Enum.«-frequencies/1-fun-0-/2», Term.getMapKeys_single, hit, Erlang.maps.«update/3»,
        Erlang.erlang.«is_map/1», present]
    · refine ⟨fun entry member => ?_, fun key => ?_⟩
      · rcases List.mem_cons.mp member with rfl | member
        · exact ⟨x, _, rfl⟩
        · exact counts.1 entry member
      · by_cases same : key = x
        · subst same
          simp [lookup_cons, List.count_append, seen]
        · simp [lookup_cons, same, counts.2 key, List.count_append,
            Ne.symm same]

/-- The `lists:foldl/3` copy inside `Enum.frequencies/1` counts every remaining integer. -/
theorem fold (depth : Nat) (ys : List Int) :
    ∀ (xs : List Int) (entries : List (Term × Term)), Counts xs entries →
      ∃ final, Elixir.Enum.«-frequencies/1-lists^foldl/2-/3»
          (Dispatcher.ofTable Erlang.program.fun_table depth) (Term.list (ys.map .integer))
          (.map entries) (.function false "Elixir.Enum" "-frequencies/1-fun-0-" 2 #[]) =
        .ok (.map final) ∧ Counts (xs ++ ys) final := by
  induction ys with
  | nil =>
    intro xs entries counts
    refine ⟨entries, ?_, by simpa using counts⟩
    simp [Elixir.Enum.«-frequencies/1-lists^foldl/2-/3», Erlang.erlang.«is_function/2»]
  | cons y ys ih =>
    intro xs entries counts
    obtain ⟨next, stepped, nextCounts⟩ := step xs y entries counts
    obtain ⟨final, folded, finalCounts⟩ := ih (xs ++ [y]) next nextCounts
    refine ⟨final, ?_, by simpa using finalCounts⟩
    simp only [List.map_cons, Term.list]
    rw [Elixir.Enum.«-frequencies/1-lists^foldl/2-/3»]
    simp [stepped, folded]

/-- The integer a key holds; every key of a frequency map is an integer. -/
def keyOf : Term → Int
  | .integer key => key
  | _ => 0

/-- `Enum.frequencies/1` binds each distinct integer of `xs` to its number of occurrences. -/
theorem frequencies_entries (depth : Nat) (xs : List Int) :
    ∃ entries : List (Term × Term),
      Elixir.Enum.«frequencies/1» (Dispatcher.ofTable Erlang.program.fun_table depth)
          (Term.list (xs.map .integer)) = .ok (.map entries) ∧
      ∃ keys : List Int, keys.Nodup ∧ (∀ key, key ∈ keys ↔ key ∈ xs) ∧
        Term.mapEntries entries = keys.map fun key => (.integer key, .integer (xs.count key)) := by
  obtain ⟨final, folded, counts⟩ := fold depth xs [] [] ⟨by simp, by simp [Term.mapLookup]⟩
  simp only [List.nil_append] at counts
  have isList : Erlang.erlang.«is_list/1» (Term.list (xs.map .integer)) = .ok Term.true := by
    cases xs <;> rfl
  refine ⟨final, ?_, ?_⟩
  · simp [Elixir.Enum.«frequencies/1», isList, folded]
  -- Every visible binding is an integer key bound to its count.
  have visible (entry : Term × Term) (member : entry ∈ Term.mapEntries final) :
      entry = (.integer (keyOf entry.1), .integer (xs.count (keyOf entry.1))) ∧
        xs.count (keyOf entry.1) ≠ 0 := by
    obtain ⟨key, count, rfl⟩ := counts.1 entry (Term.mem_of_mem_mapEntries member)
    have bound := Term.mapLookup_of_mem_mapEntries member
    rw [counts.2 key] at bound
    by_cases zero : xs.count key = 0 <;> simp_all [keyOf]
  obtain ⟨keys, keysDef⟩ : ∃ keys : List Int,
      keys = (Term.mapEntries final).map fun entry => keyOf entry.1 := ⟨_, rfl⟩
  have shape : Term.mapEntries final = keys.map fun key => (.integer key, .integer (xs.count key)) := by
    simp only [keysDef, List.map_map]
    conv => lhs; rw [← List.map_id (Term.mapEntries final)]
    exact List.map_congr_left fun entry member => (visible entry member).1
  refine ⟨keys, ?_, fun key => ⟨fun member => ?_, fun member => ?_⟩, shape⟩
  · have distinct := Term.mapEntries_distinct final
    rw [shape] at distinct
    exact (List.pairwise_map.mp distinct).imp fun apart same => apart (by simp [same])
  · rw [keysDef] at member
    obtain ⟨entry, entryMember, rfl⟩ := List.mem_map.mp member
    exact List.count_pos_iff.mp (Nat.pos_of_ne_zero (visible entry entryMember).2)
  · have present : Term.mapLookup (Term.mapEntries final) (.integer key) =
        some (.integer (xs.count key)) := by
      rw [Term.mapLookup_mapEntries, counts.2 key]
      simp [List.count_eq_zero, member]
    rw [shape] at present
    have found (ks : List Int) (bound : Term.mapLookup
        (ks.map fun k => (.integer k, .integer (xs.count k))) (.integer key) ≠ none) : key ∈ ks := by
      induction ks with
      | nil => simp [Term.mapLookup] at bound
      | cons k ks ih =>
        rw [List.map_cons, lookup_cons] at bound
        by_cases same : key = k
        · simp [same]
        · simp only [same, ite_false] at bound
          exact List.mem_cons_of_mem _ (ih bound)
    exact found keys (by simp [present])

end Day01.Frequencies
