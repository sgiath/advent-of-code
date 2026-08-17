defmodule AdventOfCode.Year2024.Day13.Test do
  use ExUnit.Case, async: true

  alias AdventOfCode.Year2024.Day13

  @nx_solver &Day13.nx_solver/1

  doctest Day13

  describe "part 1" do
    test "native Elixir" do
      assert Day13.part1(Day13.test_input()) == 480
      assert Day13.part1(Day13.input()) == 35_574
    end

    test "Nx computation" do
      assert Day13.part1(Day13.test_input(), @nx_solver) == 480
      assert Day13.part1(Day13.input(), @nx_solver) == 35_574
    end
  end

  describe "part 2" do
    test "native Elixir" do
      assert Day13.part2(Day13.test_input()) == 875_318_608_908
      assert Day13.part2(Day13.input()) == 80_882_098_756_071
    end

    test "Nx computation" do
      assert Day13.part2(Day13.test_input(), @nx_solver) == 875_318_608_908
      assert Day13.part2(Day13.input(), @nx_solver) == 80_882_098_756_071
    end
  end
end
