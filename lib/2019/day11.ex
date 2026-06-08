defmodule AdventOfCode.Year2019.Day11 do
  @moduledoc ~S"""
  https://adventofcode.com/2019/day/11
  """
  use AdventOfCode, year: 2019, day: 11

  alias AdventOfCode.Parser
  alias AdventOfCode.Year2019.Intcode

  @black 0
  @white 1
  @left 0
  @right 1
  @start {0, 0}

  # =============================================================================================
  # Input
  # =============================================================================================

  @impl AdventOfCode
  def test_input do
    """
    3,100,104,1,104,0,3,100,104,0,104,0,3,100,104,1,104,0,3,100,104,1,104,0,3,100,104,0,104,1,3,100,104,1,104,0,3,100,104,1,104,0,99
    """
  end

  def parse(input) do
    Parser.intcode(input)
  end

  # =============================================================================================
  # Part 1
  # =============================================================================================

  @impl AdventOfCode
  def part1(input) do
    input
    |> parse()
    |> run_robot(@black)
    |> count_painted()
  end

  defp count_painted(%{painted: painted}) do
    MapSet.size(painted)
  end

  # =============================================================================================
  # Part 2
  # =============================================================================================

  @impl AdventOfCode
  def part2(input) do
    input
    |> parse()
    |> run_robot(@white)
    |> render_registration()
  end

  defp render_registration(%{panels: panels}) do
    panels
    |> white_panels()
    |> render_panels(panels)
  end

  defp white_panels(panels) do
    for {position, @white} <- panels, do: position
  end

  defp render_panels([], _panels), do: ""

  defp render_panels(positions, panels) do
    {min_x, max_x, min_y, max_y} = bounds(positions)

    # Only white panels matter for the final registration. The bounds keep the
    # output tight around the painted letters.
    min_y..max_y
    |> Enum.map(fn y ->
      min_x..max_x
      |> Enum.map(fn x ->
        if Map.get(panels, {x, y}, @black) == @white, do: "#", else: " "
      end)
      |> Enum.join()
      |> String.trim_trailing()
    end)
    |> Enum.join("\n")
  end

  # =============================================================================================
  # Utils
  # =============================================================================================

  defp run_robot(program, start_color) do
    computer = Intcode.start_link(program, self(), self())

    # The robot state is kept outside Intcode. The program only asks for the
    # current panel color and answers with alternating paint and turn commands.
    robot = %{
      computer: computer,
      panels: starting_panels(start_color),
      painted: MapSet.new(),
      position: @start,
      direction: :up,
      next_output: :paint
    }

    Intcode.run_program_async(computer)
    await_robot(robot)
  end

  defp await_robot(%{computer: computer} = robot) do
    receive do
      {:intcode_input_request, ^computer} ->
        # The camera reports black for any panel that has never been painted.
        Intcode.send_input(computer, panel_color(robot))
        await_robot(robot)

      {:intcode_output, ^computer, output} ->
        # Outputs always come in pairs: first paint the current panel, then turn
        # and move one step forward.
        output
        |> apply_output(robot)
        |> await_robot()

      {:intcode_halt, ^computer} ->
        finish_robot(robot)
    end
  end

  defp finish_robot(%{next_output: :paint, computer: computer} = robot) do
    GenServer.stop(computer, :normal, 1_000)
    %{robot | computer: nil}
  end

  defp apply_output(color, %{next_output: :paint} = robot) when color in [@black, @white] do
    # Painting a panel also marks it as visited for Part 1, even if it is later
    # repainted back to black.
    %{
      robot
      | panels: Map.put(robot.panels, robot.position, color),
        painted: MapSet.put(robot.painted, robot.position),
        next_output: :turn
    }
  end

  defp apply_output(turn, %{next_output: :turn} = robot) when turn in [@left, @right] do
    direction = turn(robot.direction, turn)

    # After turning, the robot always moves exactly one panel in its new
    # direction before the next camera read.
    %{
      robot
      | direction: direction,
        position: move(robot.position, direction),
        next_output: :paint
    }
  end

  defp starting_panels(@black), do: %{}
  defp starting_panels(@white), do: %{@start => @white}

  defp panel_color(%{panels: panels, position: position}) do
    Map.get(panels, position, @black)
  end

  defp turn(:up, @left), do: :left
  defp turn(:up, @right), do: :right
  defp turn(:right, @left), do: :up
  defp turn(:right, @right), do: :down
  defp turn(:down, @left), do: :right
  defp turn(:down, @right), do: :left
  defp turn(:left, @left), do: :down
  defp turn(:left, @right), do: :up

  defp move({x, y}, :up), do: {x, y - 1}
  defp move({x, y}, :right), do: {x + 1, y}
  defp move({x, y}, :down), do: {x, y + 1}
  defp move({x, y}, :left), do: {x - 1, y}

  defp bounds([{x, y} | positions]) do
    Enum.reduce(positions, {x, x, y, y}, fn {x, y}, {min_x, max_x, min_y, max_y} ->
      {min(min_x, x), max(max_x, x), min(min_y, y), max(max_y, y)}
    end)
  end
end
