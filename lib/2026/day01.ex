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

  def parse(input) do
    input
    |> String.split(["\n"], trim: true)
    |> Enum.map(&String.to_integer/1)
  end

  # =============================================================================================
  # Part 1
  # =============================================================================================

  @impl AdventOfCode
  def part1(input) do
    input
    |> parse()
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_val, freq} -> freq end, :desc)
    |> Enum.take(3)
    |> Enum.product_by(fn {val, _freq} -> val end)
  end

  # =============================================================================================
  # Part 2
  # =============================================================================================

  @impl AdventOfCode
  def part2(input) do
    input
    |> parse()
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_val, freq} -> freq end, :asc)
    |> Enum.take(3)
    |> Enum.product_by(fn {val, _freq} -> val end)
  end
end
