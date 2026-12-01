module
public import Day01.Parse
public import Day01.Spec
@[expose] public section

/-! The laws of the day 1 laws module, stated as Lynx generates them. -/

namespace Day01.Laws
open Lynx Day01.Spec Day01.Select Day01.Parse
open Elixir.AdventOfCode.Year2026.Day01.LawsTest

/-- An `and` that returns `true` had both operands return `true`. -/
theorem both {left right : Except Exception Term} {badbool : Bool}
    (holds : Lynx.Except.andAlso left right badbool = .ok Term.true) :
    left = .ok Term.true ∧ right = .ok Term.true := by
  rw [Lynx.Except.andAlso_eq] at holds
  cases left with
  | error exception => simp at holds
  | ok value =>
    simp only [Except.ok_bind] at holds
    split at holds <;> simp_all

theorem product_ints (xs : List Int) : «product/1» (ints xs) = .ok (.integer (xs.foldr (· * ·) 1)) := by
  simp only [ints]
  induction xs with
  | nil => simp [«product/1»]
  | cons head tail ih =>
    simp only [List.map_cons, Term.list]
    rw [«product/1»]
    simp [ih]

theorem enum_product (depth : Nat) (xs : List Int) :
    Elixir.Enum.«product/1» (Dispatcher.ofTable Erlang.program.fun_table depth) (ints xs) =
      .ok (.integer (xs.foldr (· * ·) 1)) := by
  have folded (xs : List Int) (acc : Int) :
      Elixir.Enum.«-product/1-lists^foldl/2-/2» (ints xs) (.integer acc) =
        .ok (.integer (acc * xs.foldr (· * ·) 1)) := by
    simp only [ints]
    induction xs generalizing acc with
    | nil => simp [Elixir.Enum.«-product/1-lists^foldl/2-/2»]
    | cons head tail ih =>
      simp only [List.map_cons, Term.list]
      rw [Elixir.Enum.«-product/1-lists^foldl/2-/2»]
      simp [ih, Int.mul_left_comm, Int.mul_assoc]
  simp [Elixir.Enum.«product/1», isList, folded]

/-- `select(numbers, count, order)` picks `count` numbers by frequency for every list of integers,
nonnegative count and order. -/
theorem select_law (numbers count order : Term)
    (requires : «select_picks_by_frequency:requires/3» numbers count order = .ok Term.true) :
    ∃ bound : Nat, ∀ depth : Nat, bound ≤ depth →
      Lynx.apply «select_picks_by_frequency:ensures/3» Erlang.program.fun_table depth numbers count order =
        .ok Term.true := by
  obtain ⟨rest, ordered⟩ := both requires
  obtain ⟨rest, nonnegative⟩ := both rest
  obtain ⟨listed, integer⟩ := both rest
  obtain ⟨xs, rfl⟩ := ints_of_integer_list numbers listed
  obtain ⟨c, rfl⟩ : ∃ c : Int, count = .integer c := by
    cases count <;> simp [Erlang.erlang.«is_integer/1»] at integer
    exact ⟨_, rfl⟩
  obtain ⟨n, rfl⟩ : ∃ n : Nat, c = n := by
    simp [Erlang.erlang.«>=/2_eq»] at nonnegative
    exact ⟨c.toNat, by omega⟩
  obtain ⟨descending, rfl⟩ : ∃ descending : Bool, order = orderAtom descending := by
    by_cases desc : order = .atom "desc"
    · exact ⟨true, by simp [desc]⟩
    · by_cases asc : order = .atom "asc"
      · exact ⟨false, by simp [asc]⟩
      · simp [desc, asc] at ordered
  refine ⟨3, fun depth atLeast => ?_⟩
  obtain ⟨d, rfl⟩ : ∃ d, depth = d + 3 := ⟨depth - 3, by omega⟩
  obtain ⟨ranking, nodup, members, rankingOrdered, selected⟩ := select_ranking d xs n descending
  have valid := selection_valid descending xs ranking n nodup members rankingOrdered
  simp only [ints, orderAtom, List.map_take] at selected valid
  simp [Lynx.apply, «select_picks_by_frequency:ensures/3», ints, orderAtom, selected, valid]

/-- What `part1`/`part2` compute on the puzzle text of a list of integers: parsing reads the list
back, `select/3` returns the first three keys of a valid ranking, and both products agree. -/
theorem answer_facts (descending : Bool) (d : Nat) (xs : List Int) :
    ∃ (text : Term) (ranking : List Int) (product : Int),
      «render/1» (ints xs) = .ok text ∧
      Elixir.AdventOfCode.Year2026.Day01.«parse/1» (Dispatcher.ofTable Erlang.program.fun_table (d + 3))
        text = .ok (ints xs) ∧
      Elixir.AdventOfCode.Year2026.Day01.«select/3» (Dispatcher.ofTable Erlang.program.fun_table (d + 3))
        (ints xs) (.integer 3) (orderAtom descending) = .ok (ints (ranking.take 3)) ∧
      «frequency_selection?/4» (ints xs) (ints (ranking.take 3)) (.integer 3) (orderAtom descending) =
        .ok (.atom "true") ∧
      Elixir.Enum.«product/1» (Dispatcher.ofTable Erlang.program.fun_table (d + 3))
        (ints (ranking.take 3)) = .ok (.integer product) ∧
      «product/1» (ints (ranking.take 3)) = .ok (.integer product) := by
  obtain ⟨text, rendered, parsed⟩ := render_parse (d + 3) xs
  obtain ⟨ranking, nodup, members, rankingOrdered, selected⟩ := select_ranking d xs 3 descending
  exact ⟨text, ranking, _, rendered, parsed, selected,
    selection_valid descending xs ranking 3 nodup members rankingOrdered,
    enum_product (d + 3) (ranking.take 3), product_ints (ranking.take 3)⟩

/-- `part1` on the puzzle text of any list of integers multiplies three most frequent numbers. -/
theorem part1_law (numbers : Term)
    (requires : «part1_multiplies_most_frequent:requires/1» numbers = .ok Term.true) :
    ∃ bound : Nat, ∀ depth : Nat, bound ≤ depth →
      Lynx.apply «part1_multiplies_most_frequent:ensures/1» Erlang.program.fun_table depth numbers =
        .ok Term.true := by
  obtain ⟨xs, rfl⟩ := ints_of_integer_list numbers requires
  refine ⟨3, fun depth atLeast => ?_⟩
  obtain ⟨d, rfl⟩ : ∃ d, depth = d + 3 := ⟨depth - 3, by omega⟩
  obtain ⟨text, ranking, product, rendered, parsed, selected, valid, multiplied, specified⟩ :=
    answer_facts true d xs
  simp only [orderAtom, ite_true] at selected valid
  simp [Lynx.apply, «part1_multiplies_most_frequent:ensures/1», Elixir.AdventOfCode.Year2026.Day01.«part1/1»,
    «solves?/4», rendered, parsed, selected, valid, multiplied, specified]

/-- `part2` on the puzzle text of any list of integers multiplies three least frequent numbers. -/
theorem part2_law (numbers : Term)
    (requires : «part2_multiplies_least_frequent:requires/1» numbers = .ok Term.true) :
    ∃ bound : Nat, ∀ depth : Nat, bound ≤ depth →
      Lynx.apply «part2_multiplies_least_frequent:ensures/1» Erlang.program.fun_table depth numbers =
        .ok Term.true := by
  obtain ⟨xs, rfl⟩ := ints_of_integer_list numbers requires
  refine ⟨3, fun depth atLeast => ?_⟩
  obtain ⟨d, rfl⟩ : ∃ d, depth = d + 3 := ⟨depth - 3, by omega⟩
  obtain ⟨text, ranking, product, rendered, parsed, selected, valid, multiplied, specified⟩ :=
    answer_facts false d xs
  simp only [orderAtom, Bool.false_eq_true, ite_false] at selected valid
  simp [Lynx.apply, «part2_multiplies_least_frequent:ensures/1», Elixir.AdventOfCode.Year2026.Day01.«part2/1»,
    «solves?/4», rendered, parsed, selected, valid, multiplied, specified]

end Day01.Laws
