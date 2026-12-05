defmodule AdventOfCode.Year2022.Day14 do
  @moduledoc ~S"""
  https://adventofcode.com/2022/day/14

  ## Optimization Notes

  The key optimization is **path backtracking**. Instead of restarting each sand grain
  from (500, 0), we track the falling path in a stack. When sand settles, we backtrack
  to the previous position (which will now try alternate directions since the one
  we just came from is blocked). This transforms the algorithm from O(n * h) to O(n + h)
  where n = number of grains and h = depth.
  """
  use AdventOfCode, year: 2022, day: 14

  # =============================================================================================
  # input
  # =============================================================================================

  @impl AdventOfCode
  def test_input do
    """
    498,4 -> 498,6 -> 496,6
    503,4 -> 502,4 -> 502,9 -> 494,9
    """
  end

  def parse(input) do
    rocks =
      input
      |> String.split(["\n"], trim: true)
      |> Enum.map(&parse_line/1)
      |> Enum.map(&fill_gaps/1)
      |> List.flatten()

    lowest =
      rocks
      |> Enum.map(&elem(&1, 1))
      |> Enum.max()

    {MapSet.new(rocks), lowest}
  end

  def parse_line(line) do
    line
    |> String.split([",", " -> "], trim: true)
    |> Enum.map(&String.to_integer/1)
    |> Enum.chunk_every(2)
    |> Enum.map(&List.to_tuple/1)
  end

  def fill_gaps(line, acc \\ [])

  def fill_gaps([{x1, y1}, {x2, y2} | rest], acc) do
    acc =
      for x <- range(x1, x2), y <- range(y1, y2), reduce: acc do
        acc -> [{x, y} | acc]
      end

    fill_gaps([{x2, y2} | rest], acc)
  end

  def fill_gaps([_last_point], acc), do: acc

  # =============================================================================================
  # part 1
  # =============================================================================================

  @impl AdventOfCode
  def part1(input) do
    {rocks, lowest} = parse(input)
    rock_count = MapSet.size(rocks)

    # Path-based simulation: track path as stack, backtrack when sand settles
    final_size = simulate1(rocks, lowest, [{500, 0}])

    final_size - rock_count
  end

  # Sand fell into abyss - simulation complete
  defp simulate1(world, lowest, [{_x, y} | _path]) when y > lowest do
    MapSet.size(world)
  end

  defp simulate1(world, lowest, path) do
    {_move, world, path} = step(world, nil, path)
    simulate1(world, lowest, path)
  end

  # =============================================================================================
  # part 2
  # =============================================================================================

  @impl AdventOfCode
  def part2(input) do
    {rocks, lowest} = parse(input)
    rock_count = MapSet.size(rocks)
    floor = lowest + 2

    final_size = simulate2(rocks, floor, [{500, 0}])

    final_size - rock_count
  end

  # Path is empty - source is blocked, simulation complete
  defp simulate2(world, _floor, []) do
    MapSet.size(world)
  end

  defp simulate2(world, floor, path) do
    {_move, world, path} = step(world, floor, path)
    simulate2(world, floor, path)
  end

  # =============================================================================================
  # utils
  # =============================================================================================

  @doc """
  One step of the grain at the head of `path`, the stack of cells it fell through from the source.

  The grain moves down, else down-left, else down-right (`:fall`, its new cell is pushed on the
  path). When all three are taken, or it stands on the `floor` (`nil` for no floor), it comes to
  rest: it joins the `world` and is popped off the path. The next grain would fall the same way,
  so it continues from the cell that is now on top instead of from the source.
  """
  def step(world, floor, [{x, y} | rest] = path) do
    down = {x, y + 1}
    down_left = {x - 1, y + 1}
    down_right = {x + 1, y + 1}

    cond do
      y + 1 == floor -> {:rest, MapSet.put(world, {x, y}), rest}
      not MapSet.member?(world, down) -> {:fall, world, [down | path]}
      not MapSet.member?(world, down_left) -> {:fall, world, [down_left | path]}
      not MapSet.member?(world, down_right) -> {:fall, world, [down_right | path]}
      true -> {:rest, MapSet.put(world, {x, y}), rest}
    end
  end

  # =============================================================================================
  # visualization
  # =============================================================================================
  #
  # `mix advent_of_code.visualize --year 2022 --day 14 --part1 --test`

  @impl AdventOfCode
  defdelegate visualize(input, opts), to: __MODULE__.Visualization, as: :frames
end
