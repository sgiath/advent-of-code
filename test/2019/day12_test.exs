defmodule AdventOfCode.Year2019.Day12.Test do
  use ExUnit.Case, async: true

  alias AdventOfCode.Year2019.Day12

  doctest AdventOfCode.Year2019.Day12

  @example_input """
  <x=-1, y=0, z=2>
  <x=2, y=-10, z=-7>
  <x=4, y=-8, z=8>
  <x=3, y=5, z=-1>
  """

  test "part 1" do
    assert Day12.total_energy_after(@example_input, 10) == 179
    assert Day12.total_energy_after(Day12.test_input(), 100) == 1940
    assert Day12.part1(Day12.input()) == 7013
  end

  test "part 2" do
    assert Day12.part2(@example_input) == 2772
    assert Day12.part2(Day12.test_input()) == 4_686_774_924
    assert Day12.part2(Day12.input()) == 324_618_307_124_784
  end
end
