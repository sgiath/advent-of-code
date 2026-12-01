module
public import Day01.Frequencies
public import Day01.Terms
public import Day01.Keysort
@[expose] public section

/-! `Day01.select/3` returns the first `count` keys of a ranking of the distinct integers of its
input by frequency: descending for `:desc`, ascending for `:asc`. -/

namespace Day01.Select
open Lynx Day01.Keysort Day01.Frequencies

/-- The `{key, count}` binding of the frequency map and its count, as `sort_by/3` pairs them. -/
def ranked (xs : List Int) (key : Int) : Term × Int :=
  (.tuple #[.integer key, .integer (xs.count key)], xs.count key)

/-- The key of a `{key, count}` binding. -/
def bindingKey : Term → Int
  | .tuple ⟨[.integer key, _]⟩ => key
  | _ => 0

@[simp] theorem bindingKey_ranked (xs : List Int) (key : Int) : bindingKey (ranked xs key).1 = key := by
  simp [ranked, bindingKey]

/-- A permutation of the image of an injective map is the image of a permutation. -/
theorem perm_map_inverse {α β : Type} (f : α → β) (g : β → α) (inverse : ∀ a, g (f a) = a)
    {l : List β} {ks : List α} (perm : l.Perm (ks.map f)) :
    (l.map g).Perm ks ∧ l = (l.map g).map f := by
  refine ⟨by simpa [List.map_map, Function.comp_def, inverse] using perm.map g, ?_⟩
  conv => lhs; rw [← List.map_id l]
  rw [List.map_map]
  refine List.map_congr_left fun b member => ?_
  obtain ⟨a, _, rfl⟩ := List.mem_map.mp (perm.subset member)
  simp [inverse]

/-- Keys that are integers never match the atom keys `sort_by/3` and `map/2` look for. -/
theorem getMapKeys_atom (xs : List Int) (entries : List (Term × Term)) (keys : List Int)
    (shape : Term.mapEntries entries = keys.map fun key => (.integer key, .integer (xs.count key)))
    (name : String) (rest : List Term) :
    Term.getMapKeys (.atom name :: rest) (.map entries) = [] := by
  have miss : Term.mapLookup entries (.atom name) = none := by
    rw [← Term.mapLookup_mapEntries, shape]
    simp [Term.mapLookup]
  simp only [Term.mapLookup, Term.equalExact_eq_decide] at miss
  simp [Term.getMapKeys, miss]

/-- `maps:fold/3` with the reducer of `sort_by(_, mapper, :desc)` prepends each binding paired
with its count. -/
theorem fold_desc (depth : Nat) (xs : List Int) (keys : List Int) (acc : List Term) :
    (keys.map fun key => ((.integer key : Term), (.integer (xs.count key) : Term))).foldlM
        (m := Except Exception)
        (fun acc' (entry : Term × Term) => (Dispatcher.ofTable Erlang.program.fun_table (depth + 2)).pure
          (.function false "Elixir.Enum" "-sort_by/3-anonymous-2-" 3
            #[.function false "Elixir.Enum" "-sort_by/3-fun-1-" 2
              #[.function false "Elixir.AdventOfCode.Year2026.Day01" "-select/3-fun-1-" 1 #[]]])
          #[entry.1, entry.2, acc'])
        (Term.list acc) =
      .ok (Term.list ((keys.reverse.map fun key => entry (ranked xs key)) ++ acc)) := by
  induction keys generalizing acc with
  | nil => rfl
  | cons key keys ih =>
    simp only [List.map_cons, List.foldlM_cons]
    have step := ih (entry (ranked xs key) :: acc)
    simp [Elixir.Enum.«-sort_by/3-anonymous-2-/4», Elixir.Enum.«-sort_by/3-fun-1-/3»,
      Elixir.AdventOfCode.Year2026.Day01.«-select/3-fun-1-/1», ranked, entry] at step ⊢
    exact step

/-- `maps:fold/3` over the frequency map with the reducer of `sort_by(_, mapper, :desc)`. -/
theorem fold_map_desc (depth : Nat) (xs : List Int) (entries : List (Term × Term)) (keys : List Int)
    (shape : Term.mapEntries entries = keys.map fun key => (.integer key, .integer (xs.count key))) :
    Erlang.maps.«fold/3» (m := Except Exception) (Dispatcher.ofTable Erlang.program.fun_table (depth + 2))
        (.function false "Elixir.Enum" "-sort_by/3-anonymous-2-" 3
          #[.function false "Elixir.Enum" "-sort_by/3-fun-1-" 2
            #[.function false "Elixir.AdventOfCode.Year2026.Day01" "-select/3-fun-1-" 1 #[]]])
        .nil (.map entries) =
      .ok (Term.list (keys.reverse.map fun key => entry (ranked xs key))) := by
  simp only [Erlang.maps.«fold/3», shape]
  simpa using fold_desc depth xs keys []

/-- `List.keysort(list, 1, :asc)` on `{value, count}` tuples. -/
theorem keysort_asc (pairs : List (Term × Int)) :
    ∃ sorted : List (Term × Int),
      Elixir.List.«keysort/3» (Term.list (pairs.map entry)) (.integer 1) (.atom "asc") =
        .ok (Term.list (sorted.map entry)) ∧
      sorted.Perm pairs ∧ sorted.Pairwise (fun a b => a.2 ≤ b.2) := by
  obtain ⟨sorted, returned, perm, ordered⟩ := keysort_entries pairs
  refine ⟨sorted, ?_, perm, ordered⟩
  simp [Elixir.List.«keysort/3», isList, Erlang.erlang.«is_integer/1», returned]

/-- The `lists:foldl/3` copy inside `List.foldl/3` with the reducer of `sort_by/3` collects the
first element of each tuple in reverse. -/
theorem foldl_first (depth : Nat) (pairs : List (Term × Int)) (acc : List Term) :
    Elixir.List.«-foldl/3-lists^foldl/2-/3» (Dispatcher.ofTable Erlang.program.fun_table depth)
        (Term.list (pairs.map entry)) (Term.list acc)
        (.function false "Elixir.Enum" "-sort_by/3-fun-0-" 2 #[]) =
      .ok (Term.list ((pairs.map Prod.fst).reverse ++ acc)) := by
  induction pairs generalizing acc with
  | nil =>
    simp [Elixir.List.«-foldl/3-lists^foldl/2-/3», Erlang.erlang.«is_function/2»]
  | cons pair pairs ih =>
    simp only [List.map_cons, Term.list]
    rw [Elixir.List.«-foldl/3-lists^foldl/2-/3»]
    have step := ih (pair.1 :: acc)
    simp [Elixir.Enum.«-sort_by/3-fun-0-/2», entry, Erlang.erlang.«element/2»] at step ⊢
    simpa using step

/-- The mapper `select/3` passes to `sort_by/3`: the count of a `{key, count}` binding. -/
abbrev byCount : Term := .function false "Elixir.AdventOfCode.Year2026.Day01" "-select/3-fun-1-" 1 #[]

/-- `Enum.sort_by(frequencies, mapper, :desc)` returns the bindings of a key-sorted permutation of
the frequency map in reverse. -/
theorem sort_by_desc (depth : Nat) (xs : List Int) (entries : List (Term × Term)) (keys : List Int)
    (shape : Term.mapEntries entries = keys.map fun key => (.integer key, .integer (xs.count key))) :
    ∃ sorted : List (Term × Int),
      sorted.Perm (keys.reverse.map (ranked xs)) ∧ sorted.Pairwise (fun a b => a.2 ≤ b.2) ∧
      Elixir.Enum.«sort_by/3» (Dispatcher.ofTable Erlang.program.fun_table (depth + 2)) (.map entries)
          byCount (.atom "desc") = .ok (Term.list (sorted.map Prod.fst).reverse) := by
  obtain ⟨sorted, returned, perm, ordered⟩ := keysort_asc (keys.reverse.map (ranked xs))
  refine ⟨sorted, perm, ordered, ?_⟩
  have folded := fold_map_desc depth xs entries keys shape
  have collected := foldl_first (depth + 2) sorted []
  simp [Function.comp_def] at returned folded
  have notList : Erlang.erlang.«is_list/1» (.map entries) = .ok Term.false := rfl
  simp [Elixir.Enum.«sort_by/3», Erlang.erlang.«is_function/2», notList,
    getMapKeys_atom xs entries keys shape, folded, returned, Elixir.List.«foldl/3», isList,
    Erlang.erlang.«is_function/1», collected]

/-- `Enum.take/2` with a nonnegative count takes a prefix. -/
theorem take_prefix (depth : Nat) (terms : List Term) (count : Nat) :
    Elixir.Enum.«take/2» (Dispatcher.ofTable Erlang.program.fun_table depth) (Term.list terms)
        (.integer count) = .ok (Term.list (terms.take count)) := by
  have listed (terms : List Term) (count : Nat) :
      Elixir.Enum.«take_list/2» (Term.list terms) (.integer count) = .ok (Term.list (terms.take count)) := by
    induction terms generalizing count with
    | nil =>
      cases count with
      | zero => simp [Elixir.Enum.«take_list/2»]
      | succ count =>
        rw [show ((count + 1 : Nat) : Int) = Int.ofNat (count + 1) from rfl,
          Elixir.Enum.«take_list/2».eq_def]
        rfl
    | cons head tail ih =>
      cases count with
      | zero => simp [Elixir.Enum.«take_list/2»]
      | succ count =>
        rw [show ((count + 1 : Nat) : Int) = Int.ofNat (count + 1) from rfl,
          Elixir.Enum.«take_list/2».eq_def]
        simp only [Term.list, List.take_succ_cons]
        have step := ih count
        simp [step]
  cases count with
  | zero => simp [Elixir.Enum.«take/2»]
  | succ count =>
    have positive := listed terms (count + 1)
    rw [Elixir.Enum.«take/2».eq_def]
    split
    · rename_i matched
      simp at matched
      omega
    · simpa [isList, Erlang.erlang.«is_integer/1»] using positive

/-- `Enum.map/2` with the first-element function `select/3` ends with recovers the keys. -/
theorem map_keys (depth : Nat) (xs : List Int) (keys : List Int) :
    Elixir.Enum.«map/2» (Dispatcher.ofTable Erlang.program.fun_table depth)
        (Term.list (keys.map fun key => (ranked xs key).1))
        (.function false "Elixir.AdventOfCode.Year2026.Day01" "-select/3-fun-0-" 1 #[]) =
      .ok (Term.list (keys.map .integer)) := by
  have mapped (keys : List Int) :
      Elixir.Enum.«-map/2-lists^map/1-/2» (Dispatcher.ofTable Erlang.program.fun_table depth)
          (Term.list (keys.map fun key => (ranked xs key).1))
          (.function false "Elixir.AdventOfCode.Year2026.Day01" "-select/3-fun-0-" 1 #[]) =
        .ok (Term.list (keys.map .integer)) := by
    induction keys with
    | nil => simp [Elixir.Enum.«-map/2-lists^map/1-/2», Erlang.erlang.«is_function/2»]
    | cons key keys ih =>
      simp only [List.map_cons, Term.list]
      rw [Elixir.Enum.«-map/2-lists^map/1-/2»]
      simp only [ranked] at ih
      simp [ih, ranked, Elixir.AdventOfCode.Year2026.Day01.«-select/3-fun-0-/1»]
  simp [Elixir.Enum.«map/2», isList, mapped]

/-- `lists:reverse/1` reverses a proper list. -/
theorem reverse_list (terms : List Term) :
    Erlang.lists.«reverse/1» (Term.list terms) = .ok (Term.list terms.reverse) := by
  have reversed (terms acc : List Term) :
      Erlang.lists.«reverse/2» (Term.list terms) (Term.list acc) = .ok (Term.list (terms.reverse ++ acc)) := by
    induction terms generalizing acc with
    | nil => simp [Erlang.lists.«reverse/2»]
    | cons head tail ih => simpa [Erlang.lists.«reverse/2»] using ih (head :: acc)
  match terms with
  | [] => rfl
  | [_] => rfl
  | [_, _] => rfl
  | a :: b :: c :: rest =>
    have := reversed (c :: rest) [b, a]
    simp only [Term.list] at this ⊢
    rw [Erlang.lists.«reverse/1»]
    all_goals first | (simp; done) | simpa using this

/-- The pair builder `sort_by(_, mapper, :asc)` maps the frequency map with. -/
abbrev pairWithCount : Term := .function false "Elixir.Enum" "-sort_by/3-fun-3-" 1 #[byCount]

/-- `maps:fold/3` with the reducer `Enum.map/2` uses for maps prepends each binding paired with
its count. -/
theorem fold_asc (depth : Nat) (xs : List Int) (keys : List Int) (acc : List Term) :
    (keys.map fun key => ((.integer key : Term), (.integer (xs.count key) : Term))).foldlM
        (m := Except Exception)
        (fun acc' (entry : Term × Term) => (Dispatcher.ofTable Erlang.program.fun_table (depth + 3)).pure
          (.function false "Elixir.Enum" "-map/2-anonymous-3-" 3
            #[.function false "Elixir.Enum" "-map/2-fun-0-" 2 #[pairWithCount]])
          #[entry.1, entry.2, acc'])
        (Term.list acc) =
      .ok (Term.list ((keys.reverse.map fun key => entry (ranked xs key)) ++ acc)) := by
  induction keys generalizing acc with
  | nil => rfl
  | cons key keys ih =>
    simp only [List.map_cons, List.foldlM_cons]
    have step := ih (entry (ranked xs key) :: acc)
    simp [Elixir.Enum.«-map/2-anonymous-3-/4», Elixir.Enum.«-map/2-fun-0-/3»,
      Elixir.Enum.«-sort_by/3-fun-3-/2», Elixir.AdventOfCode.Year2026.Day01.«-select/3-fun-1-/1»,
      ranked, entry] at step ⊢
    exact step

/-- `Enum.map(frequencies, pair_with_count)` lists each binding paired with its count. -/
theorem map_asc (depth : Nat) (xs : List Int) (entries : List (Term × Term)) (keys : List Int)
    (shape : Term.mapEntries entries = keys.map fun key => (.integer key, .integer (xs.count key))) :
    Elixir.Enum.«map/2» (Dispatcher.ofTable Erlang.program.fun_table (depth + 3)) (.map entries)
        pairWithCount = .ok (Term.list (keys.map fun key => entry (ranked xs key))) := by
  have folded : Erlang.maps.«fold/3» (m := Except Exception)
      (Dispatcher.ofTable Erlang.program.fun_table (depth + 3))
      (.function false "Elixir.Enum" "-map/2-anonymous-3-" 3
        #[.function false "Elixir.Enum" "-map/2-fun-0-" 2 #[pairWithCount]])
      .nil (.map entries) = .ok (Term.list (keys.reverse.map fun key => entry (ranked xs key))) := by
    simp only [Erlang.maps.«fold/3», shape]
    simpa using fold_asc depth xs keys []
  have notList : Erlang.erlang.«is_list/1» (.map entries) = .ok Term.false := rfl
  simp at folded
  simp [Elixir.Enum.«map/2», notList, getMapKeys_atom xs entries keys shape, folded, reverse_list]

/-- `Enum.map(sorted, &elem(&1, 0))` as `sort_by/3` ends. -/
theorem map_first (depth : Nat) (pairs : List (Term × Int)) :
    Elixir.Enum.«map/2» (Dispatcher.ofTable Erlang.program.fun_table depth) (Term.list (pairs.map entry))
        (.function false "Elixir.Enum" "-sort_by/3-fun-2-" 1 #[]) =
      .ok (Term.list (pairs.map Prod.fst)) := by
  have mapped (pairs : List (Term × Int)) :
      Elixir.Enum.«-map/2-lists^map/1-/2» (Dispatcher.ofTable Erlang.program.fun_table depth)
          (Term.list (pairs.map entry)) (.function false "Elixir.Enum" "-sort_by/3-fun-2-" 1 #[]) =
        .ok (Term.list (pairs.map Prod.fst)) := by
    induction pairs with
    | nil => simp [Elixir.Enum.«-map/2-lists^map/1-/2», Erlang.erlang.«is_function/2»]
    | cons pair pairs ih =>
      simp only [List.map_cons, Term.list]
      rw [Elixir.Enum.«-map/2-lists^map/1-/2»]
      simp [ih, entry, Elixir.Enum.«-sort_by/3-fun-2-/1», Erlang.erlang.«element/2»]
  simp [Elixir.Enum.«map/2», isList, mapped]

/-- `Enum.sort_by(frequencies, mapper, :asc)` returns the bindings of a key-sorted permutation of
the frequency map. -/
theorem sort_by_asc (depth : Nat) (xs : List Int) (entries : List (Term × Term)) (keys : List Int)
    (shape : Term.mapEntries entries = keys.map fun key => (.integer key, .integer (xs.count key))) :
    ∃ sorted : List (Term × Int),
      sorted.Perm (keys.map (ranked xs)) ∧ sorted.Pairwise (fun a b => a.2 ≤ b.2) ∧
      Elixir.Enum.«sort_by/3» (Dispatcher.ofTable Erlang.program.fun_table (depth + 3)) (.map entries)
          byCount (.atom "asc") = .ok (Term.list (sorted.map Prod.fst)) := by
  obtain ⟨sorted, returned, perm, ordered⟩ := keysort_asc (keys.map (ranked xs))
  refine ⟨sorted, perm, ordered, ?_⟩
  have listed := map_asc depth xs entries keys shape
  have firsts := map_first (depth + 3) sorted
  simp [Function.comp_def] at returned
  simp [Elixir.Enum.«sort_by/3», Erlang.erlang.«is_function/2», listed, returned, firsts]

/-- How `select/3` ranks two keys: the first occurs at least as often for `:desc`, at most as
often for `:asc`. -/
def Outranks (descending : Bool) (xs : List Int) (a b : Int) : Prop :=
  if descending then xs.count b ≤ xs.count a else xs.count a ≤ xs.count b

/-- A key-sorted permutation of the bindings of some keys is the bindings of a count-sorted
permutation of the keys. -/
theorem sorted_keys (xs keys : List Int) (sorted : List (Term × Int))
    (perm : sorted.Perm (keys.map (ranked xs))) (ordered : sorted.Pairwise fun a b => a.2 ≤ b.2) :
    ∃ ranking : List Int, ranking.Perm keys ∧ ranking.Pairwise (fun a b => xs.count a ≤ xs.count b) ∧
      sorted = ranking.map (ranked xs) := by
  obtain ⟨inverse, shape⟩ := perm_map_inverse (ranked xs) (fun pair => bindingKey pair.1) (by simp) perm
  refine ⟨_, inverse, ?_, shape⟩
  rw [shape] at ordered
  exact (List.pairwise_map.mp ordered).imp fun le => by simpa [ranked] using le

/-- `select(numbers, count, order)` takes the first `count` keys of a ranking of the distinct
integers of `numbers` by frequency. -/
theorem select_ranking (depth : Nat) (xs : List Int) (count : Nat) (descending : Bool) :
    ∃ ranking : List Int, ranking.Nodup ∧ (∀ key, key ∈ ranking ↔ key ∈ xs) ∧
      ranking.Pairwise (Outranks descending xs) ∧
      Elixir.AdventOfCode.Year2026.Day01.«select/3»
          (Dispatcher.ofTable Erlang.program.fun_table (depth + 3)) (Term.list (xs.map .integer))
          (.integer count) (.atom (if descending then "desc" else "asc")) =
        .ok (Term.list ((ranking.take count).map .integer)) := by
  obtain ⟨entries, counted, keys, nodup, members, shape⟩ := frequencies_entries (depth + 3) xs
  cases descending with
  | false =>
    obtain ⟨sorted, perm, ordered, returned⟩ := sort_by_asc depth xs entries keys shape
    obtain ⟨ranking, rankingPerm, rankingOrdered, rfl⟩ := sorted_keys xs keys sorted perm ordered
    refine ⟨ranking, rankingPerm.nodup_iff.mpr nodup, fun key => (rankingPerm.mem_iff).trans (members key),
      rankingOrdered.imp fun le => by simpa [Outranks] using le, ?_⟩
    have taken := take_prefix (depth + 3) (ranking.map fun key => (ranked xs key).1) count
    have mapped := map_keys (depth + 3) xs (ranking.take count)
    simp only [List.map_map, Function.comp_def] at returned
    simp at taken mapped
    simp [Elixir.AdventOfCode.Year2026.Day01.«select/3», counted, returned, taken, mapped]
  | true =>
    obtain ⟨sorted, perm, ordered, returned⟩ := sort_by_desc (depth + 1) xs entries keys shape
    obtain ⟨ranking, rankingPerm, rankingOrdered, rfl⟩ :=
      sorted_keys xs keys.reverse sorted perm ordered
    have reversedPerm : ranking.reverse.Perm keys := (List.reverse_perm ranking).trans
      (rankingPerm.trans (List.reverse_perm keys))
    refine ⟨ranking.reverse, reversedPerm.nodup_iff.mpr nodup,
      fun key => (reversedPerm.mem_iff).trans (members key), ?_, ?_⟩
    · exact List.pairwise_reverse.mpr (rankingOrdered.imp fun le => by simpa [Outranks] using le)
    have taken := take_prefix (depth + 3) (ranking.reverse.map fun key => (ranked xs key).1) count
    have mapped := map_keys (depth + 3) xs (ranking.reverse.take count)
    simp only [List.map_map, Function.comp_def, ← List.map_reverse] at returned
    simp at taken mapped
    simp [Elixir.AdventOfCode.Year2026.Day01.«select/3», counted, returned, taken, mapped]

end Day01.Select
