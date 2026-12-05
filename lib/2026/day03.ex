defmodule AdventOfCode.Year2026.Day03 do
  @moduledoc ~S"""
  https://adventofcode.com/2026/day/3
  """
  use AdventOfCode, year: 2026, day: 03

  import Bitwise

  # =============================================================================================
  # input
  # =============================================================================================

  @impl AdventOfCode
  def test_input do
    """
    #.###
    .##.#
    ##.##
    .#.#.
    .##.#
    """
  end

  # =============================================================================================
  # part 1
  # =============================================================================================

  @impl AdventOfCode
  def part1(input), do: count_squares(input, :aligned)

  # =============================================================================================
  # part 2
  # =============================================================================================

  @impl AdventOfCode
  def part2(input), do: count_squares(input, :all)

  # =============================================================================================
  # utils
  # =============================================================================================

  # Every square (axis-aligned or rotated) has a unique minimum-{row, col} corner A = {r1, c1}
  # and clockwise neighbor B = {r2, c2} with dr = r2 - r1 >= 0 and dc = c2 - c1 > 0.
  # Rotating (dr, dc) 90° clockwise gives (dc, -dr), uniquely determining corners D and C.
  # Grid-aligned squares (Part 1) are the special case dr = 0 (max_r2 = r1); allowing rotations
  # (Part 2) lets dr grow up to c1, after which D's column (c1 - dr) is negative.
  #
  # The input binary is the grid: each row takes `stride = width + 1` bytes (the row and its
  # newline), so `{row, col}` is the byte at `row * stride + col`. `:binary.matches/2` returns the
  # trees in scan order, which is the sorted `{row, col}` order the corner argument relies on.
  defp count_squares(input, mode) do
    width =
      case :binary.match(input, "\n") do
        {width, 1} -> width
        :nomatch -> byte_size(input)
      end

    stride = width + 1
    # `+ 1` counts the last row whether or not the input ends with a newline.
    height = div(byte_size(input) + 1, stride)
    trees = for {pos, 1} <- :binary.matches(input, "#"), do: {div(pos, stride), rem(pos, stride)}

    do_count_squares(trees, input, stride, height, mode, 0)
  end

  defp do_count_squares([], _grid, _stride, _height, _mode, acc), do: acc

  defp do_count_squares([{r1, c1} | rest], grid, stride, height, mode, acc) do
    max_r2 = if mode == :aligned, do: r1, else: r1 + c1
    acc = count_from_corner(rest, r1, c1, max_r2, grid, stride, height, acc)
    do_count_squares(rest, grid, stride, height, mode, acc)
  end

  defp count_from_corner([{r2, _c2} | _rest], _r1, _c1, max_r2, _grid, _stride, _height, acc) when r2 > max_r2 do
    acc
  end

  # C is the bottom-most corner, at row `r2 + dc`. Requiring it inside the grid skips pairs that
  # cannot form a square and keeps both lookups in range: `:binary.at/2` raises past the end of
  # the binary, D's row `r1 + dc` is never below C's, and `max_r2` keeps both columns >= 0.
  defp count_from_corner([{r2, c2} | rest], r1, c1, max_r2, grid, stride, height, acc)
       when c2 > c1 and r2 + c2 - c1 < height do
    dr = r2 - r1
    dc = c2 - c1

    acc =
      if tree?(grid, stride, r1 + dc, c1 - dr) and tree?(grid, stride, r2 + dc, c2 - dr) do
        acc + 1
      else
        acc
      end

    count_from_corner(rest, r1, c1, max_r2, grid, stride, height, acc)
  end

  defp count_from_corner([_ | rest], r1, c1, max_r2, grid, stride, height, acc) do
    count_from_corner(rest, r1, c1, max_r2, grid, stride, height, acc)
  end

  defp count_from_corner([], _r1, _c1, _max_r2, _grid, _stride, _height, acc), do: acc

  # Inlined because this runs for every candidate pair (~215k in Part 2 on the real input); as a
  # local call it made Part 2 about 15% slower.
  @compile {:inline, tree?: 4}
  defp tree?(grid, stride, row, col), do: :binary.at(grid, row * stride + col) == ?#

  # =============================================================================================
  # visualization
  # =============================================================================================
  #
  # `mix advent_of_code.visualize --year 2026 --day 03 --part2 --test`

  @impl AdventOfCode
  defdelegate visualize(input, opts), to: __MODULE__.Visualization, as: :frames

  # =============================================================================================
  # bitmask solution
  # =============================================================================================
  #
  # Packs each row of the grid into a single arbitrary-precision integer where bit `c` is 1 iff
  # column `c` has a tree (`#`), stored in a tuple for O(1) row indexing.
  #
  # Using the same canonical `(r1, dr, dc)` square representation as `count_squares/2` (`dr >= 0`,
  # `dc >= 1`), a square with top-most corner `A = {r1, c1}` has its four corners at:
  #
  #   A = {r1,           c1          }  -> bit c1 of `masks[r1]`
  #   B = {r1 + dr,      c1 + dc     }  -> bit c1 of `masks[r1 + dr] >>> dc`
  #   D = {r1 + dc,      c1 - dr     }  -> bit c1 of `masks[r1 + dc] <<< dr`
  #   C = {r1 + dr + dc, c1 + dc - dr}  -> bit c1 of `masks[r1 + dr + dc] >>> (dc - dr)` when
  #                                        `dc >= dr`, else `masks[r1 + dr + dc] <<< (dr - dc)`
  #
  # Shifting aligns every corner's bit onto position `c1` so all columns are tested in parallel:
  # - `>>> k` moves bit `c1 + k` down to `c1` (columns past the right edge read as 0).
  # - `<<< k` moves bit `c1 - k` up to `c1` (columns with `c1 < k` read as 0, and bits shifted
  #   past the right edge are cleared when ANDed with `row_a`, which only has bits within width).
  #
  # ANDing all four aligned rows leaves bit `c1` set iff all four corners are `#`. The number of
  # set bits (`popcount`) is the number of squares with that `(r1, dr, dc)` across the whole row.

  def part1_bitmask(input) do
    input
    |> parse_bitmasks()
    |> count_bitmask(:aligned)
  end

  def part2_bitmask(input) do
    input
    |> parse_bitmasks()
    |> count_bitmask(:all)
  end

  defp parse_bitmasks(input) do
    input
    |> String.split("\n", trim: true)
    |> Enum.map(&row_to_mask(&1, 0, 0))
    |> List.to_tuple()
  end

  defp row_to_mask(<<?#, rest::binary>>, bit, acc) do
    tree_bit = 1 <<< bit
    row_to_mask(rest, bit + 1, acc ||| tree_bit)
  end

  defp row_to_mask(<<_char, rest::binary>>, bit, acc), do: row_to_mask(rest, bit + 1, acc)

  defp row_to_mask(<<>>, _bit, acc), do: acc

  defp count_bitmask(masks, mode) do
    do_count_bitmask(masks, tuple_size(masks), mode, 0, 0)
  end

  defp do_count_bitmask(_masks, h, _mode, r1, acc) when r1 >= h - 1, do: acc

  defp do_count_bitmask(masks, h, mode, r1, acc) do
    row_a = elem(masks, r1)

    acc =
      if row_a == 0 do
        acc
      else
        # Bottom-most corner C sits at row `r1 + dr + dc <= h - 1` with `dc >= 1`,
        # so `dr` can be at most `h - 2 - r1` (or fixed at 0 for grid-aligned squares).
        max_dr = if mode == :aligned, do: 0, else: h - 2 - r1
        count_bitmask_dr(masks, h, r1, row_a, 0, max_dr, acc)
      end

    do_count_bitmask(masks, h, mode, r1 + 1, acc)
  end

  defp count_bitmask_dr(_masks, _h, _r1, _row_a, dr, max_dr, acc) when dr > max_dr, do: acc

  defp count_bitmask_dr(masks, h, r1, row_a, dr, max_dr, acc) do
    row_b = elem(masks, r1 + dr)

    acc =
      if row_b == 0 do
        acc
      else
        # Carry `shifted_b = row_b >>> dc` incrementally (`>>> 1` per step) so the inner loop
        # stops as soon as all bits of `row_b` have shifted out.
        count_bitmask_dc(masks, r1, row_a, dr, 1, h - 1 - r1 - dr, row_b >>> 1, acc)
      end

    count_bitmask_dr(masks, h, r1, row_a, dr + 1, max_dr, acc)
  end

  defp count_bitmask_dc(_masks, _r1, _row_a, _dr, dc, max_dc, shifted_b, acc) when dc > max_dc or shifted_b == 0 do
    acc
  end

  defp count_bitmask_dc(masks, r1, row_a, dr, dc, max_dc, shifted_b, acc) do
    # Short-circuit after A&B and A&B&D: on sparse grids most triples have no partial match,
    # avoiding the remaining row lookups and bignum shifts.
    ab = row_a &&& shifted_b

    acc =
      if ab == 0 do
        acc
      else
        shifted_d = elem(masks, r1 + dc) <<< dr
        abd = ab &&& shifted_d

        if abd == 0 do
          acc
        else
          row_c = elem(masks, r1 + dr + dc)
          shifted_c = if dc >= dr, do: row_c >>> (dc - dr), else: row_c <<< (dr - dc)
          popcount(abd &&& shifted_c, acc)
        end
      end

    count_bitmask_dc(masks, r1, row_a, dr, dc + 1, max_dc, shifted_b >>> 1, acc)
  end

  # Brian Kernighan's bit count: `n &&& (n - 1)` clears the lowest set bit,
  # so this loops once per matched square rather than once per column.
  defp popcount(0, acc), do: acc
  defp popcount(n, acc), do: popcount(n &&& n - 1, acc + 1)

  # =============================================================================================
  # benchmarks
  # =============================================================================================
  #
  # `mix advent_of_code.bench --year 2026 --day 03`
  #
  #   part 1  | big (141x141, 7.6% trees) | small (5x5, 64% trees)
  #   --------+---------------------------+-----------------------
  #   coords  | 217.6 μs (2.53x faster)   | 1.30 μs
  #   bitmask | 549.9 μs                  | 0.75 μs (1.73x faster)
  #
  #   part 2  | big (141x141, 7.6% trees) | small (5x5, 64% trees)
  #   --------+---------------------------+-----------------------
  #   coords  |  6.42 ms (3.71x faster)   | 1.66 μs
  #   bitmask | 23.85 ms                  | 0.94 μs (1.77x faster)
  #
  # - `big`: coords win both parts because the grid is sparse (1,511 trees = 7.6%). They scan the
  #   binary once for the trees and then only pair trees: within one row in Part 1, and ~215k
  #   `(A, B)` pairs in Part 2 (pruned by `r2 <= r1 + c1` and C's row), each costing at most two
  #   byte lookups. Bitmasks visit up to H*(H-1)/2 (~9.9k) `(r1, dc)` row pairs in Part 1 and up
  #   to ~H^3/6 (~467k) `(r1, dr, dc)` triples in Part 2 (the early exits skip about 1-2% of
  #   them), using 141-bit bignum shifts that allocate on the heap.
  # - `small`: bitmasks win both parts because the grid is dense (64%) and narrow enough to stay
  #   in BEAM small integers (no bignum allocations), so one AND tests every column at once.

  @impl AdventOfCode
  def bench do
    [
      %{
        part1_coords: &part1/1,
        part1_bitmask: &part1_bitmask/1
      },
      %{
        part2_coords: &part2/1,
        part2_bitmask: &part2_bitmask/1
      }
    ]
  end
end
