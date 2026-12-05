defmodule AdventOfCode.Year2026.Day05.Test do
  use ExUnit.Case, async: true

  alias AdventOfCode.Year2026.Day05

  doctest Day05

  test "part 1" do
    assert Day05.part1(Day05.test_input()) == 4268
    assert Day05.part1("[0->8]") == 8
    assert Day05.part1("[3] [*11]") == 732
    assert Day05.part1("[118] [/7]") == 118_269_364
    assert Day05.part1(Day05.input()) == 21_813
  end

  test "part 2" do
    assert Day05.part2(Day05.test_input()) == 35_332_647
    assert Day05.part2("[4096] [*2]") == 4096 + 8192
    assert Day05.part2("[4095] [4096] [oct]") == 4095 + 4096 + 7777
    assert Day05.part2(Day05.input()) == 41_811_222
  end
end
