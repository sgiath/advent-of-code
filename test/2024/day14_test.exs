defmodule AdventOfCode.Year2024.Day14.Test do
  use ExUnit.Case, async: true

  alias AdventOfCode.Year2024.Day14

  doctest Day14

  test "part 1" do
    assert Day14.part1(Day14.test_input(), {11, 7}) == 12
    assert Day14.part1(Day14.input()) == 230_461_440
  end

  test "part 2" do
    assert Day14.part2(Day14.input(), false) == 6668
  end

  # The animation raises when its robots end up anywhere else than the solution's.
  test "visualization" do
    for {part, input, answer} <- [{1, Day14.test_input(), 12}, {1, Day14.input(), 230_461_440}, {2, Day14.input(), 6668}] do
      last = input |> Day14.visualize(part: part, columns: 80, rows: 24) |> Enum.at(-1)

      assert AdventOfCode.Animation.fits?(last, {80, 24})
      assert last |> AdventOfCode.Animation.text() |> Enum.join("\n") =~ "Answer: #{answer}"
    end
  end
end
