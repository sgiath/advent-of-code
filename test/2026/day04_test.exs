defmodule AdventOfCode.Year2026.Day04.Test do
  use ExUnit.Case, async: true

  alias AdventOfCode.Year2026.Day04

  doctest Day04

  test "part 1" do
    [part1_example, _part2_example] = Day04.test_input()

    assert Day04.part1(part1_example) == 16
    assert Day04.part1(Day04.input()) == 7956
  end

  test "part 2" do
    [_part1_example, part2_example] = Day04.test_input()

    assert Day04.part2(part2_example) == 16
    assert Day04.part2(Day04.input()) == 1768
  end

  test "Clifford-Clifford FFT" do
    [part1_example, part2_example] = Day04.test_input()

    assert Day04.part1_fft(part1_example) == 16
    assert Day04.part1_fft(Day04.input()) == 7956

    assert Day04.part2_fft(part2_example) == 16
    assert Day04.part2_fft(Day04.input()) == 1768

    # Edge cases: single char, all wildcards, wildcard trap (r?v -> 3), nearly periodic
    assert Day04.part2_fft("?") == 1
    assert Day04.part2_fft("???") == 1
    assert Day04.part2_fft("r?v") == 3
    assert Day04.part2_fft(String.duplicate("r", 100) <> "g") == 101
  end
end
