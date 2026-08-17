defmodule AdventOfCode.Year2024.Day13 do
  @moduledoc ~S"""
  https://adventofcode.com/2024/day/13
  """
  use AdventOfCode, year: 2024, day: 13

  # =============================================================================================
  # Input
  # =============================================================================================

  @impl AdventOfCode
  def test_input do
    """
    Button A: X+94, Y+34
    Button B: X+22, Y+67
    Prize: X=8400, Y=5400

    Button A: X+26, Y+66
    Button B: X+67, Y+21
    Prize: X=12748, Y=12176

    Button A: X+17, Y+86
    Button B: X+84, Y+37
    Prize: X=7870, Y=6450

    Button A: X+69, Y+23
    Button B: X+27, Y+71
    Prize: X=18641, Y=10279
    """
  end

  def parse(input) do
    input
    |> String.split(["\n\n"], trim: true)
    |> Enum.map(fn machine ->
      ["Button A: " <> button_a, "Button B: " <> button_b, "Prize: " <> prize] =
        String.split(machine, ["\n"], trim: true)

      {ax, ay} = parse_data(button_a)
      {bx, by} = parse_data(button_b)
      {px, py} = parse_data(prize)

      {{ax, ay}, {bx, by}, {px, py}}
    end)
  end

  def parse_data(button) do
    ["X", x, "Y", y] = String.split(button, ["+", "=", ", "])
    {String.to_integer(x), String.to_integer(y)}
  end

  # =============================================================================================
  # Part 1
  # =============================================================================================

  @impl AdventOfCode
  def part1(input, solver \\ &native_solver/1) do
    input
    |> parse()
    |> Enum.map(solver)
    |> Enum.sum()
  end

  # =============================================================================================
  # Part 2
  # =============================================================================================

  @impl AdventOfCode
  def part2(input, solver \\ &native_solver/1) do
    adj = 10_000_000_000_000

    input
    |> parse()
    |> Enum.map(fn {a, b, {px, py}} -> {a, b, {adj + px, adj + py}} end)
    |> Enum.map(solver)
    |> Enum.sum()
  end

  # =============================================================================================
  # Utils
  # =============================================================================================

  @doc """
  Calculate solution using Cramer's method
  """
  def native_solver({{ax, ay}, {bx, by}, {px, py}}) do
    a = (px * by - py * bx) / (ax * by - ay * bx)
    b = (ax * py - ay * px) / (ax * by - ay * bx)

    fa = floor(a)
    fb = floor(b)

    if fa == a and fb == b do
      fa * 3 + fb
    else
      0
    end
  end

  @doc """
  Solve with `Nx.LinAlg.solve/2`.

  `solve` always promotes integer tensors to **f32** (`Nx.Type.to_floating/1`
  merges any integer type with f32). f32 has ~7 significant digits, so:

  * even a real integer solution like `{80, 40}` can come back as
    `80.00001` - hence the rounding dance
  * part 2 prizes are `~1e13`. At that magnitude f32 has **no fractional
    bits left**, so every solve looks like an integer. The closeness check
    then accepts every machine and the total is far too big

  Not overflow: `1e13` fits in u64. The values just get stuffed into f32.

  Use f64 so the solve has enough precision, then plug the rounded presses
  back into the original integer equations. "Close to an integer" is not
  enough - and zeroing only the non-integer button would still count the
  other one.

  ## Performance

  ~50x slower than `native_solver/1` on both the example (4 machines) and the real
  input (320). The ratio is flat because the waste is **per call**, not per
  flop.

  Cramer is a handful of BEAM multiplies (~0.5 μs/machine). This path builds
  two EXLA tensors, JIT-launches a general LU, and copies two numbers back -
  ~85 μs/machine. Just `Nx.tensor` + `to_flat_list` (no solve) is already
  ~47 μs. XLA is meant for big tensors; a 2×2 system never amortizes launch
  + host/device copy.

  Batching all 320 machines into one `{320, 2, 2}` / `{320, 2}` `solve`
  drops it to ~4 μs/machine, still slower than native Elixir. Contrast 2021 day 6,
  where Nx won by doing **one** precomputed `Nx.dot`.
  """
  def nx_solver({{ax, ay}, {bx, by}, {px, py}}) do
    [a, b] =
      [[ax, bx], [ay, by]]
      |> Nx.tensor(type: :f64)
      |> Nx.LinAlg.solve(Nx.tensor([px, py], type: :f64))
      |> Nx.round()
      |> Nx.to_flat_list()
      |> Enum.map(&trunc/1)

    if a >= 0 and b >= 0 and a * ax + b * bx == px and a * ay + b * by == py do
      a * 3 + b
    else
      0
    end
  end

  # =============================================================================================
  # Benchmark
  # =============================================================================================

  # Nx is ~50x slower: per-machine EXLA launch + copy on a 2x2 solve.
  # See `nx_solver/1` for the breakdown.

  # ##### With input big #####
  # Name                    ips        average  deviation         median         99th %
  # native_elixir        972.06        1.03 ms    ±10.63%        0.98 ms        1.44 ms
  # nx_solver             19.77       50.59 ms     ±4.37%       50.33 ms       56.37 ms
  #
  # Comparison:
  # native_elixir        972.06
  # nx_solver             19.77 - 49.18x slower +49.56 ms

  # ##### With input small #####
  # Name                    ips        average  deviation         median         99th %
  # native_elixir       77.74 K       12.86 μs    ±86.47%       12.32 μs       23.80 μs
  # nx_solver            1.62 K      618.78 μs    ±16.43%      587.25 μs      962.15 μs
  #
  # Comparison:
  # native_elixir       77.74 K
  # nx_solver            1.62 K - 48.11x slower +605.92 μs

  @impl AdventOfCode
  def bench do
    [
      %{
        native_elixir: &part1/1,
        nx_solver: fn arg -> part1(arg, &nx_solver/1) end
      },
      %{
        native_elixir: &part2/1,
        nx_solver: fn arg -> part2(arg, &nx_solver/1) end
      }
    ]
  end
end
