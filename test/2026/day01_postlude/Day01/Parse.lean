module
public import Day01.Terms
@[expose] public section

/-! `Day01.parse/1` reads back the puzzle text `render/1` writes for any list of integers. -/

namespace Day01.Parse
open Lynx
open Elixir.AdventOfCode.Year2026.Day01.LawsTest

/-- Every term `integer_list?/1` accepts is a list of integers. -/
theorem ints_of_integer_list (numbers : Term) (accepted : «integer_list?/1» numbers = .ok Term.true) :
    ∃ xs : List Int, numbers = ints xs := by
  simp only [ints]
  induction numbers using «integer_list?/1».induct with
  | case1 => exact ⟨[], rfl⟩
  | case2 head tail ih =>
    cases head <;> simp [«integer_list?/1», Erlang.erlang.«is_integer/1»] at accepted
    rename_i n
    obtain ⟨xs, rfl⟩ := ih accepted
    exact ⟨n :: xs, rfl⟩
  | case3 input notNil notCons =>
    cases input <;> simp [«integer_list?/1»] at accepted
    · exact absurd rfl notNil
    · exact absurd rfl (notCons _ _)

/-- The decimal text of an integer is nonempty, has no newline, and parses back. -/
theorem decimal (n : Int) : ∃ text : List UInt8,
    Erlang.erlang.«integer_to_binary/1» (.integer n) =
      .ok (.bitstring ⟨text.toArray⟩ 0 (Lynx.Term.Bitstring.valid_aligned _)) ∧
    text ≠ [] ∧ (10 : UInt8) ∉ text ∧
    Erlang.erlang.«binary_to_integer/1» (.bitstring ⟨text.toArray⟩ 0 (Lynx.Term.Bitstring.valid_aligned _)) =
      .ok (.integer n) := by
  obtain ⟨first, rest, text, digits, _⟩ := Erlang.erlang.integer_to_binary_decimal n
  refine ⟨_, text, by simp, ?_, ?_⟩
  · intro mem
    simp only [List.mem_append, List.mem_ite_nil_right, List.mem_cons, List.not_mem_nil, or_false] at mem
    rcases mem with ⟨_, sign⟩ | mem
    · simp at sign
    · have := digits 10 (List.mem_cons.mpr mem)
      simp at this
  · have roundtrip := Erlang.erlang.binary_to_integer_integer_to_binary n
    rw [text] at roundtrip
    simpa using roundtrip

/-- `render/1` writes each integer's text followed by a newline. -/
theorem render_terminated (xs : List Int) : ∃ pairs : List (Int × List UInt8), pairs.map Prod.fst = xs ∧
    «render/1» (Lynx.Term.list (xs.map .integer)) =
      .ok (.bitstring ⟨((pairs.map Prod.snd).flatMap (· ++ [10])).toArray⟩ 0
        (Lynx.Term.Bitstring.valid_aligned _)) ∧
    ∀ pair ∈ pairs, pair.2 ≠ [] ∧ (10 : UInt8) ∉ pair.2 ∧
      Erlang.erlang.«binary_to_integer/1»
          (.bitstring ⟨pair.2.toArray⟩ 0 (Lynx.Term.Bitstring.valid_aligned _)) =
        .ok (.integer pair.1) := by
  induction xs with
  | nil => exact ⟨[], rfl, by simp [«render/1»], by simp⟩
  | cons n xs ih =>
    obtain ⟨pairs, numbers, rendered, related⟩ := ih
    obtain ⟨text, printed, nonempty, noNewline, parsed⟩ := decimal n
    have newline : Lynx.Term.Bitstring.integerSegment (.integer 10) (.integer 8) 1 false =
        .ok (.bitstring ⟨[(10 : UInt8)].toArray⟩ 0 (Lynx.Term.Bitstring.valid_aligned _)) :=
      Lynx.Term.Bitstring.integerSegment_byte 10
    refine ⟨(n, text) :: pairs, by simp [numbers], ?_, ?_⟩
    · have textSegment := Lynx.Term.Bitstring.binarySegment_aligned ⟨text.toArray⟩
      have restSegment := Lynx.Term.Bitstring.binarySegment_aligned
        ⟨((pairs.map Prod.snd).flatMap (· ++ [10])).toArray⟩
      rw [List.map_cons, Lynx.Term.list, «render/1»]
      simp only [printed, rendered, Except.bind, bind, textSegment, restSegment, newline,
        Lynx.Term.Bitstring.append_bytes]
      simp
    · simp only [List.mem_cons, forall_eq_or_imp]
      exact ⟨⟨nonempty, noNewline, parsed⟩, related⟩

/-- When every line ends with a newline, splitting leaves an empty part after the last one. -/
theorem joined (texts : List (List UInt8)) :
    texts.flatMap (· ++ [10]) = List.intercalate [(10 : UInt8)] (texts ++ [[]]) := by
  induction texts with
  | nil => rfl
  | cons text texts ih =>
    obtain ⟨part, parts, split⟩ := List.exists_cons_of_ne_nil
      (show texts ++ [[]] ≠ [] by simp)
    rw [List.cons_append, split, List.intercalate_cons_cons, ← split, ← ih]
    simp

/-- `String.split/2` with a binary pattern is `:binary.split/3` with `[global]`. -/
theorem split (bytes : List UInt8) :
    Elixir.String.«split/2» (.bitstring ⟨bytes.toArray⟩ 0 (Lynx.Term.Bitstring.valid_aligned _))
        (.bitstring ⟨#[10]⟩ 0 (Lynx.Term.Bitstring.valid_aligned _)) =
      Erlang.binary.«split/3» (.bitstring ⟨bytes.toArray⟩ 0 (Lynx.Term.Bitstring.valid_aligned _))
        (.bitstring ⟨#[10]⟩ 0 (Lynx.Term.Bitstring.valid_aligned _))
        (Lynx.Term.list [.atom "global"]) := by
  simp [Elixir.String.«split/2», Elixir.String.«split/3», Elixir.Keyword.«get/3»,
    Lynx.Term.getMapKeys, Erlang.erlang.«is_binary/1», Erlang.erlang.«is_list/1»,
    Erlang.erlang.«is_atom/1», Erlang.lists.«keyfind/3»]

/-- `Enum.reject(&(&1 == ""))` keeps exactly the nonempty parts. -/
theorem rejected (depth : Nat) (parts : List (List UInt8)) :
    Elixir.Enum.«reject_list/2» (Lynx.Dispatcher.ofTable Erlang.program.fun_table depth)
        (Lynx.Term.list (parts.map fun part =>
          .bitstring ⟨part.toArray⟩ 0 (Lynx.Term.Bitstring.valid_aligned _)))
        (.function false "Elixir.AdventOfCode.Year2026.Day01" "-parse/1-fun-0-" 1 #[]) =
      .ok (Lynx.Term.list ((parts.filter (· ≠ [])).map fun part =>
        .bitstring ⟨part.toArray⟩ 0 (Lynx.Term.Bitstring.valid_aligned _))) := by
  induction parts with
  | nil => simp [Elixir.Enum.«reject_list/2»]
  | cons part parts ih =>
    have empty := Lynx.Term.binary_compare_eq ⟨part.toArray⟩ ⟨#[]⟩
    by_cases blank : part = []
    · subst blank
      simp [Elixir.Enum.«reject_list/2», ih, Elixir.AdventOfCode.Year2026.Day01.«-parse/1-fun-0-/1»,
        Erlang.erlang.«==/2»]
    · have differs := mt empty.mp (by simpa using blank)
      simp [Elixir.Enum.«reject_list/2», ih, Elixir.AdventOfCode.Year2026.Day01.«-parse/1-fun-0-/1»,
        Erlang.erlang.«==/2», differs, blank]

/-- `Enum.map(&String.to_integer/1)` parses each line back to its integer. -/
theorem mapped (depth : Nat) (pairs : List (Int × List UInt8))
    (parsed : ∀ pair ∈ pairs, Erlang.erlang.«binary_to_integer/1»
      (.bitstring ⟨pair.2.toArray⟩ 0 (Lynx.Term.Bitstring.valid_aligned _)) = .ok (.integer pair.1)) :
    Elixir.Enum.«-map/2-lists^map/1-/2» (Lynx.Dispatcher.ofTable Erlang.program.fun_table depth)
        (Lynx.Term.list ((pairs.map Prod.snd).map fun part =>
          .bitstring ⟨part.toArray⟩ 0 (Lynx.Term.Bitstring.valid_aligned _)))
        (.function true "erlang" "binary_to_integer" 1 #[]) =
      .ok (Lynx.Term.list ((pairs.map Prod.fst).map .integer)) := by
  induction pairs with
  | nil => simp [Elixir.Enum.«-map/2-lists^map/1-/2», Erlang.erlang.«is_function/2»]
  | cons pair pairs ih =>
    simp only [List.mem_cons, forall_eq_or_imp] at parsed
    simp only [List.map_cons, Lynx.Term.list]
    rw [Elixir.Enum.«-map/2-lists^map/1-/2»]
    simp only [Erlang.program.«erlang:binary_to_integer/1».pure,
      Elixir.AdventOfCode.Year2026.Day01.«erlang:binary_to_integer/1», parsed.1, ih parsed.2]
    rfl


/-- `render_lines/1` writes the integers' texts separated by newlines. -/
theorem render_unterminated (xs : List Int) : ∃ pairs : List (Int × List UInt8), pairs.map Prod.fst = xs ∧
    «render_lines/1» (Lynx.Term.list (xs.map .integer)) =
      .ok (.bitstring ⟨(List.intercalate [(10 : UInt8)] (pairs.map Prod.snd)).toArray⟩ 0
        (Lynx.Term.Bitstring.valid_aligned _)) ∧
    ∀ pair ∈ pairs, pair.2 ≠ [] ∧ (10 : UInt8) ∉ pair.2 ∧
      Erlang.erlang.«binary_to_integer/1»
          (.bitstring ⟨pair.2.toArray⟩ 0 (Lynx.Term.Bitstring.valid_aligned _)) =
        .ok (.integer pair.1) := by
  induction xs with
  | nil => exact ⟨[], rfl, by simp [«render_lines/1»], by simp⟩
  | cons n xs ih =>
    obtain ⟨text, printed, nonempty, noNewline, parsed⟩ := decimal n
    obtain ⟨pairs, numbers, rendered, related⟩ := ih
    refine ⟨(n, text) :: pairs, by simp [numbers], ?_, ?_⟩
    · cases xs with
      | nil =>
        obtain rfl : pairs = [] := by simpa using numbers
        simp [«render_lines/1», printed]
      | cons m ms =>
        have newline : Lynx.Term.Bitstring.integerSegment (.integer 10) (.integer 8) 1 false =
            .ok (.bitstring ⟨[(10 : UInt8)].toArray⟩ 0 (Lynx.Term.Bitstring.valid_aligned _)) :=
          Lynx.Term.Bitstring.integerSegment_byte 10
        obtain ⟨pair, rest, rfl⟩ := List.exists_cons_of_ne_nil (show pairs ≠ [] by
          rintro rfl; simp at numbers)
        have textSegment := Lynx.Term.Bitstring.binarySegment_aligned ⟨text.toArray⟩
        have restSegment := Lynx.Term.Bitstring.binarySegment_aligned
          ⟨(List.intercalate [(10 : UInt8)] (pair.2 :: rest.map Prod.snd)).toArray⟩
        simp only [List.map_cons, Lynx.Term.list] at rendered ⊢
        rw [«render_lines/1».eq_3 _ _ (by simp)]
        simp only [printed, rendered, Except.bind, bind, textSegment, restSegment, newline,
          Lynx.Term.Bitstring.append_bytes]
        simp [List.intercalate_cons_cons]
    · simp only [List.mem_cons, forall_eq_or_imp]
      exact ⟨⟨nonempty, noNewline, parsed⟩, related⟩

/-- `Day01.parse/1` reads newline-separated text back as the integers of its nonempty lines. -/
theorem parse_lines (depth : Nat) (pairs : List (Int × List UInt8)) (separated : List (List UInt8))
    (nonempty : separated ≠ []) (absent : ∀ part ∈ separated, (10 : UInt8) ∉ part)
    (kept : separated.filter (· ≠ []) = pairs.map Prod.snd)
    (related : ∀ pair ∈ pairs, Erlang.erlang.«binary_to_integer/1»
      (.bitstring ⟨pair.2.toArray⟩ 0 (Lynx.Term.Bitstring.valid_aligned _)) = .ok (.integer pair.1)) :
    Elixir.AdventOfCode.Year2026.Day01.«parse/1» (Dispatcher.ofTable Erlang.program.fun_table depth)
        (.bitstring ⟨(List.intercalate [(10 : UInt8)] separated).toArray⟩ 0
          (Lynx.Term.Bitstring.valid_aligned _)) =
      .ok (Lynx.Term.list ((pairs.map Prod.fst).map .integer)) := by
  have lines := Erlang.binary.split_global_intercalate 10 separated nonempty absent
  simp only [Elixir.AdventOfCode.Year2026.Day01.«parse/1», Except.bind, bind]
  rw [split, lines]
  simp only [Elixir.Enum.«reject/2», isList, Lynx.Except.guard, Lynx.Except.tryWith, pure, Except.pure,
    Lynx.Term.true]
  rw [rejected, kept]
  simp only [Elixir.Enum.«map/2», isList, Lynx.Except.guard, Lynx.Except.tryWith, Lynx.Term.true]
  rw [mapped depth pairs related]

/-- `render/1` writes some text that `Day01.parse/1` reads back as the same integers. -/
theorem render_parse (depth : Nat) (xs : List Int) :
    ∃ text, «render/1» (ints xs) = .ok text ∧
      Elixir.AdventOfCode.Year2026.Day01.«parse/1» (Dispatcher.ofTable Erlang.program.fun_table depth)
        text = .ok (ints xs) := by
  obtain ⟨pairs, rfl, rendered, related⟩ := render_terminated xs
  refine ⟨_, rendered, ?_⟩
  rw [joined]
  apply parse_lines depth pairs _ (by simp)
  · intro part mem
    simp only [List.mem_append, List.mem_map, List.mem_singleton] at mem
    rcases mem with ⟨pair, mem, rfl⟩ | rfl
    · exact (related pair mem).2.1
    · simp
  · rw [List.filter_append, List.filter_eq_self.mpr]
    · simp
    · intro part mem
      obtain ⟨pair, member, rfl⟩ := List.mem_map.mp mem
      simpa using (related pair member).1
  · exact fun pair mem => (related pair mem).2.2

/-- `render_lines/1` writes some text that `Day01.parse/1` reads back as the same integers. -/
theorem render_lines_parse (depth : Nat) (xs : List Int) :
    ∃ text, «render_lines/1» (ints xs) = .ok text ∧
      Elixir.AdventOfCode.Year2026.Day01.«parse/1» (Dispatcher.ofTable Erlang.program.fun_table depth)
        text = .ok (ints xs) := by
  obtain ⟨pairs, rfl, rendered, related⟩ := render_unterminated xs
  refine ⟨_, rendered, ?_⟩
  -- An empty list renders as the empty text, which splits into one empty part.
  have text : List.intercalate [(10 : UInt8)] (pairs.map Prod.snd) =
      List.intercalate [(10 : UInt8)] (if pairs = [] then [[]] else pairs.map Prod.snd) := by
    split <;> simp_all
  rw [text]
  apply parse_lines depth pairs _ (by split <;> simp_all)
  · intro part mem
    split at mem
    · simp_all
    · obtain ⟨pair, member, rfl⟩ := List.mem_map.mp mem
      exact (related pair member).2.1
  · split
    · simp_all
    · exact List.filter_eq_self.mpr fun part mem => by
        obtain ⟨pair, member, rfl⟩ := List.mem_map.mp mem
        simpa using (related pair member).1
  · exact fun pair mem => (related pair mem).2.2

end Day01.Parse
