defmodule AdventOfCode.Year2026.Day02.Test do
  use ExUnit.Case, async: true

  alias AdventOfCode.Year2026.Day02

  doctest Day02

  test "part 1" do
    [first, second, third, fourth | _part2] = Day02.test_input()

    assert Day02.part1(first) == 16
    assert Day02.part1(second) == 11
    assert Day02.part1(third) == 30
    assert Day02.part1(fourth) == 35
    assert Day02.part1(Day02.input()) == 3362
  end

  test "part 2" do
    [_first, _second, _third, _fourth, fifth, sixth, seventh, eighth] = Day02.test_input()

    assert Day02.part2(fifth) == 32
    assert Day02.part2(sixth) == 33
    assert Day02.part2(seventh) == 55
    assert Day02.part2(eighth) == 103
    assert Day02.part2(Day02.input()) == 5509
  end

  test "part 2 closed form" do
    [_first, _second, _third, _fourth, fifth, sixth, seventh, eighth] = Day02.test_input()

    assert Day02.part2_closed(fifth) == 32
    assert Day02.part2_closed(sixth) == 33
    assert Day02.part2_closed(seventh) == 55
    assert Day02.part2_closed(eighth) == 103
    assert Day02.part2_closed("rrrr") == 24
    assert Day02.part2_closed(Day02.input()) == 5509
  end

  test "Nx" do
    [first, second, third, fourth, fifth, sixth, seventh, eighth] = Day02.test_input()

    assert Day02.part1_nx(first) == 16
    assert Day02.part1_nx(second) == 11
    assert Day02.part1_nx(third) == 30
    assert Day02.part1_nx(fourth) == 35
    assert Day02.part1_nx(Day02.input()) == 3362

    assert Day02.part2_nx(fifth) == 32
    assert Day02.part2_nx(sixth) == 33
    assert Day02.part2_nx(seventh) == 55
    assert Day02.part2_nx(eighth) == 103
    assert Day02.part2_nx(Day02.input()) == 5509
  end
end
