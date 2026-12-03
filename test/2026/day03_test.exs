defmodule AdventOfCode.Year2026.Day03.Test do
  use ExUnit.Case, async: true

  alias AdventOfCode.Year2026.Day03

  doctest Day03

  @part1_examples [
    {"""
     #...#
     .....
     .....
     .....
     #...#
     """, 1},
    {"""
     .#..#
     .....
     .....
     .#..#
     .....
     """, 1},
    {"""
     .....
     .....
     .##..
     .##..
     .....
     """, 1},
    {"""
     #..#
     .##.
     .##.
     #..#
     """, 2},
    {"""
     #...#
     .....
     ..#.#
     .....
     #.#.#
     """, 2},
    {"""
     #...#..
     .......
     ..#...#
     .......
     #...#..
     .......
     ..#...#
     """, 2},
    {"""
     .##..
     .##.#
     .....
     #.##.
     ..##.
     """, 2},
    {"""
     #.#.#
     .....
     #.#.#
     .....
     #.#.#
     """, 5},
    {"""
     #####
     #####
     #####
     #####
     #####
     """, 30}
  ]

  @part2_examples [
    {"""
     #...#
     .....
     .....
     .....
     #...#
     """, 1},
    {"""
     .#...
     ....#
     .....
     #....
     ...#.
     """, 1},
    {"""
     ..#..
     .....
     #...#
     .....
     ..#..
     """, 1},
    {"""
     ....#..
     .......
     #......
     .......
     ......#
     .......
     ..#....
     """, 1},
    {"""
     #..#..#
     .......
     .......
     #..#..#
     .......
     .......
     #..#..#
     """, 6},
    {"""
     ..#....
     ....#..
     .#....#
     ...#...
     #....#.
     ..#....
     ....#..
     """, 6},
    {"""
     #######
     #######
     #######
     #######
     #######
     #######
     #######
     """, 196}
  ]

  test "part 1" do
    assert Day03.part1(Day03.test_input()) == 1

    for {input, expected} <- @part1_examples do
      assert Day03.part1(input) == expected
    end

    assert Day03.part1(Day03.input()) == 366
  end

  test "part 2" do
    assert Day03.part2(Day03.test_input()) == 5

    for {input, expected} <- @part2_examples do
      assert Day03.part2(input) == expected
    end

    assert Day03.part2(Day03.input()) == 1696
  end

  test "bitmask" do
    assert Day03.part1_bitmask(Day03.test_input()) == 1

    for {input, expected} <- @part1_examples do
      assert Day03.part1_bitmask(input) == expected
    end

    assert Day03.part1_bitmask(Day03.input()) == 366

    assert Day03.part2_bitmask(Day03.test_input()) == 5

    for {input, expected} <- @part2_examples do
      assert Day03.part2_bitmask(input) == expected
    end

    assert Day03.part2_bitmask(Day03.input()) == 1696
  end
end
