defmodule AdventOfCode.Year2019.Day11.Test do
  use ExUnit.Case, async: true

  alias AdventOfCode.Year2019.Day11

  doctest AdventOfCode.Year2019.Day11

  test "part 1" do
    assert Day11.part1(Day11.test_input()) == 6
    assert Day11.part1(Day11.input()) == 1785
  end

  test "part 2" do
    expected =
      """
      #  #   ##  ##  #      ## #### #### #  #
      #  #    # #  # #       #    # #    #  #
      ####    # #  # #       #   #  ###  ####
      #  #    # #### #       #  #   #    #  #
      #  # #  # #  # #    #  # #    #    #  #
      #  #  ##  #  # ####  ##  #### #    #  #
      """
      |> String.trim_trailing()

    assert Day11.part2(Day11.input()) == expected
  end
end
