defmodule AdventOfCode.Year2019.Day13 do
  @moduledoc ~S"""
  https://adventofcode.com/2019/day/13
  """
  use AdventOfCode, year: 2019, day: 13

  alias AdventOfCode.Parser
  alias AdventOfCode.Year2019.Intcode

  @block 2
  @paddle 3
  @ball 4

  # =============================================================================================
  # Input
  # =============================================================================================

  @impl AdventOfCode
  def test_input do
    """
    104,1,104,2,104,3,104,6,104,5,104,4,99
    """
  end

  # =============================================================================================
  # Part 1
  # =============================================================================================

  @impl AdventOfCode
  def part1(input) do
    # The cabinet draws the whole screen as x/y/tile triples before halting.
    # Part 1 only needs the final count of block tiles.
    input
    |> Parser.intcode()
    |> Intcode.run_collecting()
    |> count_tiles(@block)
  end

  # =============================================================================================
  # Part 2
  # =============================================================================================

  @impl AdventOfCode
  def part2(input) do
    # Setting address 0 to 2 enables free play. From there the arcade program
    # runs interactively, asking for joystick input while streaming screen
    # updates and score updates as output triples.
    input
    |> Parser.intcode()
    |> insert_quarters()
    |> play_game()
    |> Map.fetch!(:score)
  end

  # =============================================================================================
  # Utils
  # =============================================================================================

  defp count_tiles(outputs, tile_id) do
    # Every three outputs represent one draw command: x, y, then tile id.
    outputs
    |> Enum.chunk_every(3)
    |> Enum.count(fn
      [_x, _y, ^tile_id] -> true
      _partial -> false
    end)
  end

  defp insert_quarters(program) do
    # Memory address 0 is the "quarters inserted" slot for this program.
    List.replace_at(program, 0, 2)
  end

  defp play_game(program) do
    computer = Intcode.start_link(program, self(), self())

    # Keep enough state outside Intcode to decode output triples and decide
    # where to move the paddle when the program requests joystick input.
    game = %{
      computer: computer,
      screen: %{},
      score: 0,
      ball_x: nil,
      paddle_x: nil,
      output_buffer: []
    }

    Intcode.run_program_async(computer)
    await_game(game)
  end

  defp await_game(%{computer: computer} = game) do
    receive do
      {:intcode_input_request, ^computer} ->
        # A simple perfect-information strategy is enough: move the paddle
        # toward the latest known ball x-coordinate.
        Intcode.send_input(computer, joystick(game))
        await_game(game)

      {:intcode_output, ^computer, output} ->
        # Outputs arrive one number at a time, so buffer until a full triple is
        # ready to apply to the screen or score.
        output
        |> apply_output(game)
        |> await_game()

      {:intcode_halt, ^computer} ->
        finish_game(game)
    end
  end

  defp finish_game(%{computer: computer, output_buffer: []} = game) do
    # Stop the adapter process once Intcode has halted so tests do not leave
    # an arcade process behind.
    GenServer.stop(computer, :normal, 1_000)
    %{game | computer: nil}
  end

  defp apply_output(value, %{output_buffer: [x, y]} = game) do
    # The third value completes the command, so it can be applied immediately.
    draw(game, x, y, value)
  end

  defp apply_output(value, game) do
    %{game | output_buffer: game.output_buffer ++ [value]}
  end

  defp draw(game, -1, 0, score) do
    # The special coordinate {-1, 0} updates the seven-segment score display
    # instead of drawing a tile.
    %{game | score: score, output_buffer: []}
  end

  defp draw(game, x, y, tile) do
    # Track the full screen for completeness, plus the two x-positions needed
    # by the autoplayer.
    game = %{game | screen: Map.put(game.screen, {x, y}, tile), output_buffer: []}

    case tile do
      @paddle -> %{game | paddle_x: x}
      @ball -> %{game | ball_x: x}
      _other -> game
    end
  end

  defp joystick(%{ball_x: ball_x, paddle_x: paddle_x})
       when is_integer(ball_x) and is_integer(paddle_x) do
    # Joystick input is -1 left, 0 neutral, 1 right.
    cond do
      ball_x < paddle_x -> -1
      ball_x > paddle_x -> 1
      true -> 0
    end
  end

  defp joystick(_game), do: 0
end
