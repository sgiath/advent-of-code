defmodule AdventOfCode.Year2025.Day03 do
  @moduledoc ~S"""
  https://adventofcode.com/2025/day/3
  """
  use AdventOfCode, year: 2025, day: 03

  # =============================================================================================
  # Input
  # =============================================================================================

  @impl AdventOfCode
  def test_input do
    """
    987654321111111
    811111111111119
    234234234234278
    818181911112111
    """
  end

  def parse(input) do
    input
    |> String.split(["\n"], trim: true)
    |> Enum.map(fn bank ->
      bank
      |> String.graphemes()
      |> Enum.map(&String.to_integer/1)
    end)
  end

  # =============================================================================================
  # Part 1
  # =============================================================================================

  @impl AdventOfCode
  def part1(input) do
    input
    |> parse()
    |> Enum.map(&most_jolts/1)
    |> Enum.sum()
  end

  # =============================================================================================
  # Part 2
  # =============================================================================================

  @impl AdventOfCode
  def part2(input) do
    input
    |> parse()
    |> Enum.map(&most_jolts(&1, 12))
    |> Enum.sum()
  end

  # =============================================================================================
  # Utils
  # =============================================================================================

  defp most_jolts(bank, len \\ 2) do
    bank
    |> take_best_digits(len)
    |> Integer.undigits()
  end

  defp take_best_digits(_bank, 0), do: []

  defp take_best_digits(bank, len) do
    {digit, rest} = best_digit(bank, length(bank) - len)

    [digit | take_best_digits(rest, len - 1)]
  end

  defp best_digit([digit | rest], skips_left), do: best_digit(rest, digit, rest, skips_left)

  defp best_digit(_bank, best_digit, best_rest, 0), do: {best_digit, best_rest}
  defp best_digit([], best_digit, best_rest, _skips_left), do: {best_digit, best_rest}

  defp best_digit([digit | rest], best_digit, _best_rest, skips_left) when digit > best_digit do
    best_digit(rest, digit, rest, skips_left - 1)
  end

  defp best_digit([_digit | rest], best_digit, best_rest, skips_left) do
    best_digit(rest, best_digit, best_rest, skips_left - 1)
  end
end
