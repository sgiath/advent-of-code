module
public import Erlang.program
@[expose] public section

/-! Integer lists as the day 1 laws see them. -/

namespace Day01
open Lynx

/-- A list of integers as an Erlang term. -/
abbrev ints (xs : List Int) : Term := Term.list (xs.map .integer)

theorem isList (terms : List Term) : Erlang.erlang.«is_list/1» (Term.list terms) = .ok Term.true := by
  cases terms <;> rfl

end Day01
