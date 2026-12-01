defmodule AdventOfCode.Year2026.Day01 do
  @moduledoc ~S"""
  https://adventofcode.com/2026/day/1
  """
  use AdventOfCode, year: 2026, day: 01

  # =============================================================================================
  # Input
  # =============================================================================================

  @impl AdventOfCode
  def test_input do
    """
    57
    57
    55
    57
    76
    78
    57
    45
    43
    78
    43
    76
    43
    78
    57
    45
    57
    76
    43
    43
    76
    """
  end

  # Equivalent to `String.split(input, "\n", trim: true)`, which compiles to `:binary.split/3` with
  # `[:global, :trim_all]`. Lynx 0.2.0 only publishes proof lemmas for `[:global]`, and the parse
  # law in test/2026/day01_laws_test.exs relies on them. Switch back once Lynx covers `:trim_all`.
  def parse(input) do
    input
    |> String.split("\n")
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(&String.to_integer/1)
  end

  # =============================================================================================
  # Part 1
  # =============================================================================================

  @impl AdventOfCode
  def part1(input) do
    input
    |> parse()
    |> select(3, :desc)
    |> Enum.product()
  end

  # =============================================================================================
  # Part 2
  # =============================================================================================

  @impl AdventOfCode
  def part2(input) do
    input
    |> parse()
    |> select(3, :asc)
    |> Enum.product()
  end

  # =============================================================================================
  # utils
  # =============================================================================================

  # The `count` distinct numbers that occur most (`:desc`) or least (`:asc`) often. Ties between
  # equally frequent numbers are broken arbitrarily.
  def select(numbers, count, order) do
    numbers
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_number, frequency} -> frequency end, order)
    |> Enum.take(count)
    |> Enum.map(fn {number, _frequency} -> number end)
  end
end
