defmodule AdventOfCode.Year2026.Day02 do
  @moduledoc ~S"""
  https://adventofcode.com/2026/day/2
  """
  use AdventOfCode, year: 2026, day: 02

  import Nx, only: :sigils
  import Nx.Defn

  # =============================================================================================
  # input
  # =============================================================================================

  @distances [
    red: [red: 6, orange: 1, yellow: 2, green: 3, blue: 4, violet: 5],
    orange: [red: 5, orange: 6, yellow: 1, green: 2, blue: 3, violet: 4],
    yellow: [red: 4, orange: 5, yellow: 6, green: 1, blue: 2, violet: 3],
    green: [red: 3, orange: 4, yellow: 5, green: 6, blue: 1, violet: 2],
    blue: [red: 2, orange: 3, yellow: 4, green: 5, blue: 6, violet: 1],
    violet: [red: 1, orange: 2, yellow: 3, green: 4, blue: 5, violet: 6]
  ]

  @mapping %{
    "r" => :red,
    "o" => :orange,
    "y" => :yellow,
    "g" => :green,
    "b" => :blue,
    "v" => :violet
  }

  @impl AdventOfCode
  def test_input do
    [
      "obbvb",
      "roygbv",
      "vbgyor",
      "vvvvvv",
      "rybryb",
      "vrvbvg",
      "groovyyoyo",
      "roygbvroygbvroygbv"
    ]
  end

  def parse(input) do
    input
    |> String.split(["\n"], trim: true)
    |> List.first()
    |> String.graphemes()
    |> Enum.map(&@mapping[&1])
  end

  # =============================================================================================
  # part 1
  # =============================================================================================

  @impl AdventOfCode
  def part1(input) do
    input
    |> parse()
    |> distance()
  end

  # =============================================================================================
  # part 2
  # =============================================================================================

  @impl AdventOfCode
  def part2(input) do
    input
    |> parse()
    |> rearrange()
    |> distance()
  end

  # =============================================================================================
  # utils
  # =============================================================================================

  @doc ~S"""
  Total distance the robot travels for a program, starting at a red waypoint.

  Each instruction sends the robot forward to the next waypoint of that color, and `@distances`
  holds how far that is for every pair of colors. Repeating a color is a full cycle of 6, because
  the robot always moves on to the *next* waypoint of the color, never stays in place.

  ## Examples

      iex> "obbvb" |> AdventOfCode.Year2026.Day02.parse() |> AdventOfCode.Year2026.Day02.distance()
      16

  """
  def distance(program) do
    # Each move starts where the previous one ended; the first one starts at red
    [:red | program]
    |> Enum.zip(program)
    |> Enum.sum_by(fn {from, to} -> @distances[from][to] end)
  end

  @doc ~S"""
  Orders the program by the Elves' trick: every move should go as far as possible.

  The longest move from any color is to repeat it (distance 6), the next longest is to the color
  just behind it in the cycle (distance 5), then the one behind that (4), and so on. So the robot
  uses up every instruction of its current color, then steps back to the nearest color behind it
  that still has instructions left. A used-up color never comes back, so starting from red the
  program becomes the colors in reverse cycle order: red, violet, blue, green, yellow, orange.

  ## Examples

      iex> "rybryb" |> AdventOfCode.Year2026.Day02.parse() |> AdventOfCode.Year2026.Day02.rearrange()
      [:red, :red, :blue, :blue, :yellow, :yellow]

      iex> "vrvbvg" |> AdventOfCode.Year2026.Day02.parse() |> AdventOfCode.Year2026.Day02.rearrange()
      [:red, :violet, :violet, :violet, :blue, :green]

  """
  def rearrange(program) do
    freq = Enum.frequencies(program)

    List.flatten([
      List.duplicate(:red, Map.get(freq, :red, 0)),
      List.duplicate(:violet, Map.get(freq, :violet, 0)),
      List.duplicate(:blue, Map.get(freq, :blue, 0)),
      List.duplicate(:green, Map.get(freq, :green, 0)),
      List.duplicate(:yellow, Map.get(freq, :yellow, 0)),
      List.duplicate(:orange, Map.get(freq, :orange, 0))
    ])
  end

  # =============================================================================================
  # Formula solutions
  # =============================================================================================

  # Waypoint colors in the order they repeat along the robot's path
  @colors [:red, :orange, :yellow, :green, :blue, :violet]
  @index @colors |> Enum.with_index() |> Map.new()

  # part 2 without walking the rearranged program.
  #
  # *6n − 6 + f*, where f is how many steps forward from red the nearest non-red color in the input
  # sits (orange = 1, violet = 5)
  #
  # A move from color `a` to color `b` scores 6 minus how far `b` is behind `a` in the cycle
  # (repeating a color is 0 behind, so it scores the full 6). The rearranged program walks
  # backwards around the cycle exactly once, from red to its last color group, so the backward
  # distances add up to how far that last group is behind red. The last group is the color
  # furthest behind red, so the answer is 6 per instruction minus that distance.
  def part2_closed(input) do
    program = parse(input)

    behind_red =
      program
      |> Enum.uniq()
      |> Enum.map(&rem(6 - @index[&1], 6))
      |> Enum.max()

    6 * length(program) - behind_red
  end

  # =============================================================================================
  # Matrix solution
  # =============================================================================================

  # Distance of every move: row is the color the robot is at, column the color it goes to, both in
  # the order red, orange, yellow, green, blue, violet
  @distance_matrix ~MAT"""
  6 1 2 3 4 5
  5 6 1 2 3 4
  4 5 6 1 2 3
  3 4 5 6 1 2
  2 3 4 5 6 1
  1 2 3 4 5 6
  """s32

  def part1_nx(input) do
    input
    |> parse()
    |> to_tensor()
    |> distance_nx(@distance_matrix)
    |> Nx.to_number()
  end

  def part2_nx(input) do
    input
    |> parse()
    |> rearrange()
    |> to_tensor()
    |> distance_nx(@distance_matrix)
    |> Nx.to_number()
  end

  # The program as a tensor of color indexes (red = 0, orange = 1, ..., violet = 5)
  def to_tensor(program) do
    program
    |> Enum.map(&@index[&1])
    |> Nx.tensor()
  end

  @doc ~S"""
  Total distance of a program, calculated with matrices.

  The total only depends on how many times each move happens, not on their order. So count the
  moves into a 6x6 matrix (`move_counts/1`), multiply every count by the distance of that move
  (`distances`, the same layout) and add it all up.

  `defn` cannot read a tensor from a module attribute, so the distance matrix comes in as an
  argument.
  """
  defn distance_nx(program, distances) do
    program
    |> move_counts()
    |> Nx.multiply(distances)
    |> Nx.sum()
  end

  @doc ~S"""
  Counts the moves of a program into a 6x6 matrix: row `a`, column `b` is how many times the robot
  goes from color `a` to color `b`.

  Both ends of the moves become one-hot matrices with one row per move and a 1 in the column of
  its color. In `fromᵀ · to`, cell `[a][b]` adds 1 for every move whose row has its 1 in column `a`
  of `from` and in column `b` of `to`, which is exactly one per move from `a` to `b`.

  ## Examples

      iex> alias AdventOfCode.Year2026.Day02
      iex> "obbvb" |> Day02.parse() |> Day02.to_tensor() |> Day02.move_counts() |> Nx.to_list()
      [
        [0, 1, 0, 0, 0, 0],
        [0, 0, 0, 0, 1, 0],
        [0, 0, 0, 0, 0, 0],
        [0, 0, 0, 0, 0, 0],
        [0, 0, 0, 0, 1, 1],
        [0, 0, 0, 0, 1, 0]
      ]

  """
  defn move_counts(to) do
    # The robot starts at red (0), and every later move starts where the previous one ended
    from = Nx.concatenate([Nx.tensor([0]), to[0..-2//1]])

    Nx.dot(Nx.transpose(one_hot(from)), one_hot(to))
  end

  # One row per color, with a 1 in that color's column.
  #
  # `Nx.equal/2` returns u8 and `Nx.dot/2` keeps that type, so without the cast a move made more
  # than 255 times overflows (part 2 of the real input has one made 275 times).
  defnp one_hot(colors) do
    colors
    |> Nx.new_axis(1)
    |> Nx.equal(Nx.iota({1, 6}))
    |> Nx.as_type(:s32)
  end

  # =============================================================================================
  # Benchmarks
  # =============================================================================================
  #
  # `mix advent_of_code.bench --year 2026 --day 02` (big = 919 steps, small = 18 steps)
  #
  #   part 1       | big (919 steps)          | small (18 steps)
  #   -------------+--------------------------+-------------------------
  #   part1_matrix |  97.1 μs (2.40x faster)  |  1.93 μs (26.4x faster)
  #   part1_nx     | 233.2 μs                 | 50.95 μs
  #
  #   part 2       | big (919 steps)          | small (18 steps)
  #   -------------+--------------------------+-------------------------
  #   part2_closed |  66.6 μs (fastest)       |  1.75 μs (fastest)
  #   part2_matrix | 129.9 μs (1.95x slower)  |  2.51 μs (1.43x slower)
  #   part2_nx     | 312.6 μs (4.70x slower)  | 54.55 μs (31.1x slower)
  #
  # - All variants pay the same `parse/1` cost (`String.graphemes/1` + atom map), which is most
  #   of `part2_closed`'s ~67 μs on `big`.
  # - `part2_closed` wins Part 2 by skipping `rearrange/1` (`frequencies` + `duplicate` +
  #   `flatten`) and `distance/1` (`zip` + lookup), reducing the work after parsing to `uniq` +
  #   `length` and one subtraction.
  # - `part1_nx` / `part2_nx` trail on both sizes despite EXLA compilation: packing the list into
  #   a tensor, dispatching into EXLA, materializing two `n×6` one-hot matrices, and reading back
  #   `Nx.to_number/1` adds a ~50 μs fixed floor that dwarfs walking 18–919 elements in BEAM.

  @impl AdventOfCode
  def bench do
    [
      %{
        part1_matrix: &part1/1,
        part1_nx: &part1_nx/1
      },
      %{
        part2_matrix: &part2/1,
        part2_closed: &part2_closed/1,
        part2_nx: &part2_nx/1
      }
    ]
  end
end
