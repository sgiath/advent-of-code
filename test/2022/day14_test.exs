defmodule AdventOfCode.Year2022.Day14.Test do
  use ExUnit.Case, async: true

  alias AdventOfCode.Year2022.Day14

  doctest Day14

  test "part 1" do
    assert Day14.part1(Day14.test_input()) == 24
    assert Day14.part1(Day14.input()) == 994
  end

  test "part 2" do
    assert Day14.part2(Day14.test_input()) == 93
    assert Day14.part2(Day14.input()) == 26_283
  end

  # The animation runs `Day14.step/3` and raises when it stops at another count than the solution.
  test "visualization" do
    for {part, input, answer} <- [{1, Day14.test_input(), 24}, {2, Day14.test_input(), 93}, {1, Day14.input(), 994}] do
      frames = input |> Day14.visualize(part: part, columns: 80, rows: 24) |> Enum.to_list()

      assert Enum.all?(frames, &AdventOfCode.Animation.fits?(&1, {80, 24}))
      assert frames |> List.last() |> AdventOfCode.Animation.text() |> Enum.join("\n") =~ "Answer: #{answer} grains"
    end
  end
end
