defmodule AdventOfCode.Year2026.Day01.LawsTest do
  @moduledoc """
  Lean-checked laws for the 2026 day 1 solution: parsing reads the puzzle format back.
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

  laws "day 1" do
    postlude "day01_postlude"

    # String.split/2 calls :binary.split/3 for a nonempty binary pattern. Its branches for Regex
    # patterns, empty patterns and :parts reach code outside Lynx's model.
    cutoff &Regex.split/3
    cutoff &String.split_empty/3
    cutoff &:binary.compile_pattern/1
    cutoff &String.split_each/4
    # The laws only enumerate lists, which Enum handles without the Enumerable protocol or ranges.
    cutoff &Enumerable.reduce/3
    cutoff &Enum.map_range/4
    cutoff &Enum.reduce_range/5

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
  end
end
