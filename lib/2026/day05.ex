defmodule AdventOfCode.Year2026.Day05 do
  @moduledoc ~S"""
  https://adventofcode.com/2026/day/5
  """
  use AdventOfCode, year: 2026, day: 05

  # =============================================================================================
  # input
  # =============================================================================================

  @impl AdventOfCode
  def test_input do
    """
    [9] [*9] [/2] [1->9] [oct] [bksp]
    """
  end

  # Splitting on the brackets together with the whitespace leaves only the button labels.
  def parse(input) do
    input
    |> String.split(["[", "]", " ", "\n"], trim: true)
    |> Enum.map(&parse_button/1)
  end

  defp parse_button("oct"), do: :oct
  defp parse_button("bksp"), do: :bksp
  defp parse_button("*" <> factor), do: {:mul, String.to_integer(factor)}
  defp parse_button("/" <> divisor), do: {:div, String.to_integer(divisor)}

  # Append and replace work on the digits of the display, so their operands stay strings.
  defp parse_button(label) do
    case String.split(label, "->") do
      [from, to] -> {:replace, from, to}
      [digits] -> {:append, digits}
    end
  end

  # =============================================================================================
  # part 1
  # =============================================================================================

  @impl AdventOfCode
  def part1(input) do
    input
    |> parse()
    |> layers(fn _value -> true end)
    # layers 0..3 = the values first reached with 0, 1, 2 and 3 presses
    |> Enum.take(3 + 1)
    |> Enum.concat()
    |> Enum.sum()
  end

  # =============================================================================================
  # part 2
  # =============================================================================================

  # The display holds at most four digits. The search ends on its own once a layer finds no new
  # value, which has to happen because only 10,000 values fit.
  @impl AdventOfCode
  def part2(input) do
    input
    |> parse()
    |> layers(&(&1 <= 9999))
    |> Enum.concat()
    |> Enum.sum()
  end

  # =============================================================================================
  # search
  # =============================================================================================

  # Stream of BFS layers from 0: the n-th layer holds the values first reached with exactly n
  # presses, so the layers are disjoint and their sum counts every value once. A press depends
  # only on the displayed value, so only the newest layer has to be expanded. A value that does
  # not fit the display is dropped: that press does nothing, which leaves the display on a value
  # that is already known.
  def layers(buttons, fits?) do
    Stream.unfold({[0], MapSet.new([0])}, fn
      {[], _seen} ->
        nil

      {layer, seen} ->
        next =
          layer
          |> Enum.flat_map(fn value -> Enum.map(buttons, &press(&1, value)) end)
          |> Enum.uniq()
          |> Enum.filter(&(fits?.(&1) and &1 not in seen))

        {layer, {next, MapSet.union(seen, MapSet.new(next))}}
    end)
  end

  # =============================================================================================
  # buttons
  # =============================================================================================

  # Appending to a display of 0 replaces it: the leading zero disappears when the digits are
  # read back as an integer.
  def press({:append, digits}, value), do: String.to_integer("#{value}#{digits}")
  def press({:mul, factor}, value), do: value * factor
  def press({:div, divisor}, value), do: div(value, divisor)

  def press({:replace, from, to}, value) do
    value
    |> Integer.to_string()
    |> String.replace(from, to)
    |> String.to_integer()
  end

  def press(:oct, value) do
    value
    |> Integer.to_string(8)
    |> String.to_integer()
  end

  def press(:bksp, value), do: div(value, 10)
end
