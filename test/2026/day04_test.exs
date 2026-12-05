defmodule AdventOfCode.Year2026.Day04.Test do
  use ExUnit.Case, async: true

  alias AdventOfCode.Animation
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

  # Both views raise when what they draw disagrees with the solution, so playing them through
  # checks every candidate length and every conflicting distance they show.
  test "visualization" do
    [part1_example, part2_example] = Day04.test_input()

    for view <- ["scan", "fft"], {part, example} <- [{1, part1_example}, {2, part2_example}] do
      frames = example |> Day04.visualize(part: part, view: view, columns: 80, rows: 22) |> Enum.to_list()

      assert Enum.all?(frames, &Animation.fits?(&1, {80, 22}))
      assert frames |> List.last() |> Animation.text() |> Enum.join("\n") =~ ~r/\b16\b/
    end

    # the real Part 2 barcode is longer than any terminal: the scan shows it through a window
    last = Day04.input() |> Day04.visualize(part: 2, columns: 133, rows: 40) |> Enum.at(-1)
    assert Animation.fits?(last, {133, 40})
    assert last |> Animation.text() |> Enum.join("\n") =~ ~r/\b1768\b/

    assert_raise ArgumentError, ~r/fft view draws barcodes of up to 70 colors, got one of 20000/, fn ->
      Day04.visualize(Day04.input(), part: 2, view: "fft", columns: 200, rows: 60)
    end

    # a resized terminal continues from the same frame number, so the size must not change the frames
    counts =
      for {columns, rows} <- [{80, 22}, {200, 60}] do
        "rgb\n#{String.duplicate("rg?", 40)}g" |> Day04.visualize(part: 1, columns: columns, rows: rows) |> Enum.count()
      end

    assert [count, count] = counts
  end
end
