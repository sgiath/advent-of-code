defmodule AdventOfCode.Year2025.Day03.Test do
  use ExUnit.Case, async: true

  alias AdventOfCode.Year2025.Day03

  doctest AdventOfCode.Year2025.Day03

  test "part 1" do
    assert Day03.part1(Day03.test_input()) == 357
    assert Day03.part1(Day03.input()) == 17_301
  end

  test "part 2" do
    assert Day03.part2(Day03.test_input()) == 3_121_910_778_619
    assert Day03.part2(Day03.input()) == 172_162_399_742_349
  end
end
