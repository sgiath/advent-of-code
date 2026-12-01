defmodule AdventOfCode.Year2026.Day01.LawsTest do
  @moduledoc """
  Lean-checked laws for the 2026 day 1 solution: parsing reads the puzzle format back, `select/3`
  picks numbers by frequency, and both parts multiply such a selection.
  """
  use ExUnit.Case, async: true
  use Lynx.Case

  alias AdventOfCode.Year2026.Day01

  # The puzzle input format: one decimal integer per line, every line ends with a newline.
  def render([]), do: ""
  def render([number | rest]), do: Integer.to_string(number) <> "\n" <> render(rest)

  # The same format without a newline after the last number, which `Day01.parse/1` also accepts.
  def render_lines([]), do: ""
  def render_lines([number]), do: Integer.to_string(number)
  def render_lines([number | rest]), do: Integer.to_string(number) <> "\n" <> render_lines(rest)

  def integer_list?([]), do: true
  def integer_list?([number | rest]), do: is_integer(number) and integer_list?(rest)
  def integer_list?(_other), do: false

  # How many times `value` occurs in `list`.
  def occurrences([], _value), do: 0

  def occurrences([head | tail], value), do: if(head === value, do: 1, else: 0) + occurrences(tail, value)

  def member?([], _value), do: false
  def member?([head | tail], value), do: head === value or member?(tail, value)

  def distinct?([]), do: true
  def distinct?([head | tail]), do: not member?(tail, head) and distinct?(tail)

  # Every element of `list` is a member of `other`.
  def subset?([], _other), do: true
  def subset?([head | tail], other), do: member?(other, head) and subset?(tail, other)

  def product([]), do: 1
  def product([head | tail]), do: head * product(tail)

  # Every value of `selected` occurs at least as often (`:desc`) or at most as often (`:asc`) in
  # `list` as each value of `candidates` that was not selected.
  def dominates?(_selected, [], _list, _order), do: true

  def dominates?(selected, [candidate | candidates], list, order) do
    (member?(selected, candidate) or
       outranks?(selected, occurrences(list, candidate), list, order)) and
      dominates?(selected, candidates, list, order)
  end

  def outranks?([], _frequency, _list, _order), do: true

  def outranks?([value | values], frequency, list, :desc),
    do: occurrences(list, value) >= frequency and outranks?(values, frequency, list, :desc)

  def outranks?([value | values], frequency, list, :asc),
    do: occurrences(list, value) <= frequency and outranks?(values, frequency, list, :asc)

  # `selected` is a valid answer for picking `count` values of `list` by frequency: distinct values
  # of `list`, `count` of them unless `list` has fewer distinct values (then all of them), and none
  # of them beaten by a value left out. Ties make several selections valid.
  def frequency_selection?(list, selected, count, order) do
    distinct?(selected) and subset?(selected, list) and length(selected) <= count and
      (length(selected) === count or subset?(list, selected)) and
      dominates?(selected, list, list, order)
  end

  # `answer` is the product of a valid selection of `count` values of `numbers`. The selection
  # `Day01.select/3` makes serves as the witness.
  def solves?(answer, numbers, count, order) do
    selected = Day01.select(numbers, count, order)
    frequency_selection?(numbers, selected, count, order) and answer === product(selected)
  end

  laws "day 1" do
    postlude "day01_postlude"

    # String.split/2 calls :binary.split/3 for a nonempty binary pattern. Its branches for Regex
    # patterns, empty patterns and :parts reach code outside Lynx's model.
    cutoff &Regex.split/3
    cutoff &String.split_empty/3
    cutoff &:binary.compile_pattern/1
    cutoff &String.split_each/4
    # The laws only enumerate lists and maps, which Enum handles without the Enumerable protocol
    # or ranges.
    cutoff &Enumerable.reduce/3
    cutoff &Enum.map_range/4
    cutoff &Enum.reduce_range/5
    # Enum.take/2 slices from the end only for a negative count, which the laws exclude.
    cutoff &Enum.slice_count_and_fun/2
    # For the :desc and :asc orders the laws allow, Enum.sort_by/3 calls List.keysort/3 with :asc,
    # which uses :lists.keysort/2. Only other sorters reach :lists.sort/2.
    cutoff &:lists.sort/2
    # Lean cannot infer termination of the merges and splits of :lists.keysort/2. The proofs show
    # they return by induction on the lengths of their lists.
    termination_suffix(&:lists.keysplit_1/8, ~LEAN"partial_fixpoint", recur: true)
    termination_suffix(&:lists.keysplit_2/8, ~LEAN"partial_fixpoint", recur: true)
    termination_suffix(&:lists.keymergel/4, ~LEAN"partial_fixpoint", recur: true)
    termination_suffix(&:lists.keymerge3_1/10, ~LEAN"partial_fixpoint", recur: true)
    termination_suffix(&:lists.rkeymerge3_1/10, ~LEAN"partial_fixpoint", recur: true)

    law parse_reads_rendered_input(numbers),
      requires: integer_list?(numbers),
      expects: Day01.parse(render(numbers)) === numbers,
      proof: ~LEAN"""
      obtain ⟨xs, rfl⟩ := Day01.Parse.ints_of_integer_list numbers requires
      refine ⟨0, fun depth _ => ?_⟩
      obtain ⟨text, rendered, parsed⟩ := Day01.Parse.render_parse depth xs
      simp [Lynx.apply, «parse_reads_rendered_input:ensures/1», rendered, parsed]
      """

    law parse_reads_unterminated_input(numbers),
      requires: integer_list?(numbers),
      expects: Day01.parse(render_lines(numbers)) === numbers,
      proof: ~LEAN"""
      obtain ⟨xs, rfl⟩ := Day01.Parse.ints_of_integer_list numbers requires
      refine ⟨0, fun depth _ => ?_⟩
      obtain ⟨text, rendered, parsed⟩ := Day01.Parse.render_lines_parse depth xs
      simp [Lynx.apply, «parse_reads_unterminated_input:ensures/1», rendered, parsed]
      """

    law select_picks_by_frequency(numbers, count, order),
      requires: integer_list?(numbers) and is_integer(count) and count >= 0 and order in [:desc, :asc],
      expects: frequency_selection?(numbers, Day01.select(numbers, count, order), count, order),
      proof: ~LEAN"exact Day01.Laws.select_law _ _ _ requires"

    law part1_multiplies_most_frequent(numbers),
      requires: integer_list?(numbers),
      expects: solves?(Day01.part1(render(numbers)), numbers, 3, :desc),
      proof: ~LEAN"exact Day01.Laws.part1_law _ requires"

    law part2_multiplies_least_frequent(numbers),
      requires: integer_list?(numbers),
      expects: solves?(Day01.part2(render(numbers)), numbers, 3, :asc),
      proof: ~LEAN"exact Day01.Laws.part2_law _ requires"
  end
end
