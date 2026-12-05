defmodule AdventOfCode.Year2026.Day04 do
  @moduledoc ~S"""
  https://adventofcode.com/2026/day/4
  """
  use AdventOfCode, year: 2026, day: 04

  import Nx.Defn

  # =============================================================================================
  # input
  # =============================================================================================

  @impl AdventOfCode
  def test_input do
    [
      """
      rgbrgbrgbr
      ?rv
      o??v???y
      ??bg?v??
      ??b?????
      ???
      """,
      """
      rro??
      ?g
      ?g???
      ??r?????
      ??g?
      ??
      yy?v?o
      ???v
      b?g??
      ?y??v?or
      ????r?o
      ??
      ?????
      ?r??v?r
      """
    ]
  end

  def parse(input) do
    String.split(input, "\n", trim: true)
  end

  # =============================================================================================
  # part 1
  # =============================================================================================

  @impl AdventOfCode
  def part1(input) do
    input
    |> parse()
    |> Enum.map(&min_period/1)
    |> Enum.sum()
  end

  # =============================================================================================
  # part 2
  # =============================================================================================

  # The lines joined back together are one barcode, so this is the Part 1 search run once on a
  # 20,000 character barcode instead of 4,015 times on barcodes of 2 to 8 characters.
  @impl AdventOfCode
  def part2(input) do
    input
    |> parse()
    |> IO.iodata_to_binary()
    |> min_period()
  end

  # =============================================================================================
  # residue scan solution
  # =============================================================================================
  #
  # Instructions of length `p` print `instr[rem(i, p)]` at position `i`, so all positions with
  # the same remainder `r = rem(i, p)` get the same color. The positions `r, r + p, r + 2p, ...`
  # form the residue class `r`.
  #
  # A length `p` therefore works iff the readable colors agree inside every residue class: that
  # color becomes `instr[r]`, and a class holding only `?` can take any color. For `o??v???y`:
  #
  #   p = 4:  class 3 holds positions 3 and 7 = `v` and `y`      -> conflict, 4 does not work
  #   p = 5:  class 0 = `o`, `?`   class 1 = `?`, `?`   class 2 = `?`, `y`
  #           class 3 = `v`        class 4 = `?`                 -> works, e.g. `ovyvo`
  #
  # `p = n` always works because every class then holds a single position, so the answer is the
  # first `p` counting up from 1 that passes. Every `p` has to be tried: the output is cut off in
  # the middle of a repetition, so `p` does not have to divide `n`, and a working `p` says nothing
  # about `p + 1` (`rgrgrg` works with 2 but not with 3).
  #
  # The usual string-period tools (KMP failure function, Z-function) do not apply here, because
  # `?` makes "matches" non-transitive: in `r?v` both `r` and `v` match the `?`, but not each
  # other, so the answer is 3 and not 1.

  def min_period(barcode) do
    n = byte_size(barcode)
    Enum.find(1..max(n, 1), &valid_period?(barcode, n, &1))
  end

  # Checks the residue classes one after another, walking each class directly on the binary and
  # carrying only the one color seen in it so far. The walk stops at the first disagreement, so
  # a wrong `p` is usually rejected after a few bytes of class 0. The expensive cases are the
  # full pass over the barcode for the `p` that works, and a wrong `p` whose only conflict is
  # found late (the `adversarial` benchmark below).
  def valid_period?(barcode, n, p), do: check_residues(barcode, n, p, 0)

  defp check_residues(_barcode, _n, p, r) when r == p, do: true

  defp check_residues(barcode, n, p, r) do
    check_residue(barcode, n, p, r, nil) and check_residues(barcode, n, p, r + 1)
  end

  defp check_residue(_barcode, n, _p, i, _color) when i >= n, do: true

  # `color` is `nil` until the class shows its first readable color; `?` never changes it.
  defp check_residue(barcode, n, p, i, color) do
    case :binary.at(barcode, i) do
      ?? -> check_residue(barcode, n, p, i + p, color)
      c when is_nil(color) or c == color -> check_residue(barcode, n, p, i + p, c)
      _ -> false
    end
  end

  # =============================================================================================
  # Clifford-Clifford FFT solution
  # =============================================================================================
  #
  # Looks at the same condition from the side of the conflicts. A length `p` fails iff two
  # readable, different colors sit a multiple of `p` apart, because that puts them in the same
  # residue class. So it is enough to know, for every distance `d`, whether any such pair exists
  # exactly `d` apart:
  #
  #   1. `conflict_distances/1` computes that table for all distances at once with three FFTs.
  #   2. `find_period/4` returns the first `p` for which none of `p, 2p, 3p, ...` is in the table.
  #
  # For `o??v???y` the conflicting distances are 3 (`o`-`v`), 4 (`v`-`y`) and 7 (`o`-`y`). That
  # rules out 1 and 3 (both have the multiple 3), 2 and 4 (multiple 4), and leaves 5 as the first
  # length with no conflicting multiple.
  #
  # Step 2 reads at most n/1 + n/2 + n/3 + ... ≈ n ln n bytes whatever the barcode looks like, so
  # the whole solution is O(n log n), where the residue scan can degrade to O(n²).

  # Batches all barcodes padded with `?` to the widest line into one 2D tensor so EXLA runs a
  # single batched RFFT/IRFFT. Trailing `?` adds no conflicts and leaves every barcode's minimum
  # period unchanged.
  def part1_fft(input) do
    case parse(input) do
      [] ->
        0

      lines ->
        width = lines |> Enum.map(&byte_size/1) |> Enum.max()
        count = length(lines)

        if width <= 1 do
          count
        else
          bad =
            lines
            |> Enum.map(fn line -> [line, :binary.copy("?", width - byte_size(line))] end)
            |> IO.iodata_to_binary()
            |> Nx.from_binary(:u8)
            |> Nx.reshape({count, width})
            |> conflict_distances()
            |> Nx.to_binary()

          sum_periods_from_conflicts(bad, width, 0, count, 0)
        end
    end
  end

  def part2_fft(input) do
    barcode = input |> parse() |> IO.iodata_to_binary()
    n = byte_size(barcode)

    if n <= 1 do
      1
    else
      bad =
        barcode
        |> Nx.from_binary(:u8)
        |> conflict_distances()
        |> Nx.to_binary()

      min_period_from_conflicts(bad, 0, n)
    end
  end

  @doc ~S"""
  Flags every lag `d` (`0 <= d < n`) at which two known barcode positions disagree, in O(n log n)
  via the Clifford-Clifford wildcard cross-correlation trick.

  Let `k[i] = 1` for known colors and `0` for `?`, and `a[i] = byte[i] - ??` (so `? -> 0` and
  every color gets a distinct non-zero value). Then the mismatch energy at lag `d` is:

      E(d) = Σ k[i] k[i+d] (a[i] - a[i+d])²
           = (a² ⋆ k)[d] + (k ⋆ a²)[d] - 2 (a ⋆ a)[d]

  Every term is non-negative, so `E(d) > 0` iff lag `d` has a conflicting pair. Because the sum
  of forward and backward cross-correlations is symmetric, its Fourier spectrum is purely real:

      Ê = 2 (Re(conj(F(a²)) · F(k)) - |F(a)|²)

  Dropping the factor of 2 gives half-energies that are `0` when lag `d` is conflict-free and
  `>= 0.5` otherwise, computed in one inverse RFFT.

  ## Examples

      iex> alias AdventOfCode.Year2026.Day04
      iex> "o??v???y" |> Nx.from_binary(:u8) |> Day04.conflict_distances() |> Nx.to_list()
      [0, 0, 0, 1, 1, 0, 0, 1]

  """
  defn conflict_distances(bytes) do
    n = Nx.axis_size(bytes, -1)
    fft_len = fft_length(bytes)

    # `k` marks the readable positions, `a` is the color as a number with `?` mapped to 0.
    k = bytes |> Nx.not_equal(??) |> Nx.as_type(:f64)
    a = Nx.subtract(Nx.as_type(bytes, :f64), ??)
    a2 = Nx.multiply(a, a)

    fa = Nx.rfft(a, length: fft_len)
    fa2 = Nx.rfft(a2, length: fft_len)
    fk = Nx.rfft(k, length: fft_len)

    # A correlation `x ⋆ y` has the spectrum `conj(F(x)) · F(y)`. Only its real part is needed:
    # `cross_re` is `Re(conj(F(a²)) · F(k))` and `auto_re` is `|F(a)|²`.
    cross_re =
      Nx.add(
        Nx.multiply(Nx.real(fa2), Nx.real(fk)),
        Nx.multiply(Nx.imag(fa2), Nx.imag(fk))
      )

    auto_re =
      Nx.add(
        Nx.multiply(Nx.real(fa), Nx.real(fa)),
        Nx.multiply(Nx.imag(fa), Nx.imag(fa))
      )

    spectrum = Nx.complex(Nx.subtract(cross_re, auto_re), Nx.tensor(0.0, type: :f64))

    # Back in the distance domain only the first `n` values are real distances; the rest is
    # padding. Each value is 0 or at least 0.5 up to float rounding, so 0.25 separates the two.
    spectrum
    |> Nx.irfft(length: fft_len)
    |> Nx.slice_along_axis(0, n, axis: -1)
    |> Nx.greater(0.25)
  end

  # An FFT correlation is circular: in a transform that is too short, distance `d` would also
  # collect the pairs that are `fft_len - d` apart. Zero-padding to at least `2n - 1` (one slot
  # for every distance from `-(n - 1)` to `n - 1`) keeps them separate. The length is rounded up
  # to a power of two, a size every FFT implementation handles efficiently.
  deftransformp fft_length(bytes) do
    bytes
    |> Nx.axis_size(-1)
    |> then(&next_pow2(max(2 * &1 - 1, 2)))
  end

  defp next_pow2(m), do: next_pow2(1, m)
  defp next_pow2(p, m) when p >= m, do: p
  defp next_pow2(p, m), do: next_pow2(p * 2, m)

  # `bad` is the conflict table as a flat binary with one byte per distance (1 = conflict). In
  # Part 1 it holds `count` tables of `width` bytes back to back, one per barcode, so barcode
  # `idx` starts at `idx * width`.
  defp sum_periods_from_conflicts(_bad, _width, idx, count, acc) when idx == count, do: acc

  defp sum_periods_from_conflicts(bad, width, idx, count, acc) do
    p = min_period_from_conflicts(bad, idx * width, width)
    sum_periods_from_conflicts(bad, width, idx + 1, count, acc + p)
  end

  # A period `p` is valid iff no multiple `p, 2p, 3p, ... < n` is flagged as a conflicting lag.
  defp min_period_from_conflicts(bad, offset, n), do: find_period(bad, offset, n, 1)

  defp find_period(_bad, _offset, n, p) when p >= n, do: max(n, 1)

  defp find_period(bad, offset, n, p) do
    if no_bad_multiple?(bad, offset, n, p, p) do
      p
    else
      find_period(bad, offset, n, p + 1)
    end
  end

  defp no_bad_multiple?(_bad, _offset, n, _p, d) when d >= n, do: true

  defp no_bad_multiple?(bad, offset, n, p, d) do
    :binary.at(bad, offset + d) == 0 and no_bad_multiple?(bad, offset, n, p, d + p)
  end

  # =============================================================================================
  # visualization
  # =============================================================================================
  #
  # `mix advent_of_code.visualize --year 2026 --day 04 --part1 --test`
  #
  # Animates the residue scan, or the conflicting distances of the FFT solution with `--view fft`.

  @impl AdventOfCode
  defdelegate visualize(input, opts), to: __MODULE__.Visualization, as: :frames

  # =============================================================================================
  # benchmarks
  # =============================================================================================
  #
  # `mix advent_of_code.bench --year 2026 --day 04`
  #
  #   part 1     | big (4,015 lines, len 2..8) | small (6 lines, len 3..10)
  #   -----------+-----------------------------+----------------------------
  #   part1_scan | 1.03 ms (1.78x faster)      |  1.99 μs (24.50x faster)
  #   part1_fft  | 1.83 ms                     | 48.75 μs
  #
  #   part 2     | big (20k chars, p = 1768) | small (70 chars)         | adversarial (r*19999 + g)
  #   -----------+---------------------------+--------------------------+---------------------------
  #   part2_scan | 491.3 μs (11.00x faster)  |  2.55 μs (29.50x faster) | 2347.3 ms
  #   part2_fft  |  5.40 ms                  | 75.31 μs                 |    5.18 ms (453.4x faster)
  #
  # - `small`: EXLA dispatch overhead (~50–75 μs) dominates over a handful of `:binary.at/2`
  #   byte lookups in BEAM.
  # - `big`: residue-major scanning wins both parts (1.03 ms vs 1.83 ms on Part 1, 491 μs vs
  #   5.40 ms on Part 2) because random colors reject almost every invalid period on residue
  #   `r = 0`, visiting O(n / p) bytes per candidate with no allocations.
  # - `adversarial`: a single trailing mismatch forces scanning through every residue up to
  #   `n - 1` (O(n²), 2.35 s), while the Clifford-Clifford FFT does the same fixed O(n log n)
  #   work (5.18 ms, 453x faster).

  @impl AdventOfCode
  def bench do
    [part1_example, part2_example] = test_input()
    real = input()
    adversarial = String.duplicate("r", 19_999) <> "g"

    [
      {
        %{
          part1_scan: &part1/1,
          part1_fft: &part1_fft/1
        },
        %{
          "small" => part1_example,
          "big" => real
        }
      },
      {
        %{
          part2_scan: &part2/1,
          part2_fft: &part2_fft/1
        },
        %{
          "small" => part2_example,
          "big" => real,
          "adversarial" => adversarial
        }
      }
    ]
  end
end
