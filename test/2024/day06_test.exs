defmodule AdventOfCode.Year2024.Day06.Test do
  use ExUnit.Case, async: true

  alias AdventOfCode.Year2024.Day06

  doctest Day06

  test "part 1" do
    assert Day06.part1(Day06.test_input()) == 41
    assert Day06.part1(Day06.input()) == 5162
  end

  test "part 2" do
    assert Day06.part2(Day06.test_input()) == 6
    assert Day06.part2(Day06.input()) == 1909
  end

  # The animation raises when its rays do not add up to the answers of the solution.
  test "visualization" do
    for {part, input, answer} <- [
          {1, Day06.test_input(), "41 cells"},
          {2, Day06.test_input(), "6 obstacles"},
          {1, Day06.input(), "5162 cells"}
        ] do
      frames = input |> Day06.visualize(part: part, columns: 80, rows: 24) |> Enum.to_list()

      assert Enum.all?(frames, &AdventOfCode.Animation.fits?(&1, {80, 24}))
      assert frames |> List.last() |> AdventOfCode.Animation.text() |> Enum.join("\n") =~ "Answer: #{answer}"
    end
  end
end
