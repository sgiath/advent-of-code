defmodule AdventOfCode.Year2026.Day01.Test do
  use ExUnit.Case, async: true

  alias AdventOfCode.Year2026.Day01

  doctest Day01

  test "part 1" do
    assert Day01.part1(Day01.test_input()) == 186_276
    assert Day01.part1(Day01.input()) == 129_518_750
  end

  test "part 2" do
    assert Day01.part2(Day01.test_input()) == 193_050
    assert Day01.part2(Day01.input()) == 284_756_420
  end
end
