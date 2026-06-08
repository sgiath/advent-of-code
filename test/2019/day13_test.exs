defmodule AdventOfCode.Year2019.Day13.Test do
  use ExUnit.Case, async: true

  alias AdventOfCode.Year2019.Day13

  doctest AdventOfCode.Year2019.Day13

  @free_play_example """
  1,0,0,0,104,0,104,0,104,3,104,2,104,0,104,4,3,50,104,-1,104,0,4,50,99
  """

  test "part 1" do
    assert Day13.part1(Day13.test_input()) == 0
    assert Day13.part1(Day13.input()) == 268
  end

  test "part 2" do
    assert Day13.part2(@free_play_example) == 1
    assert Day13.part2(Day13.input()) == 13_989
  end
end
