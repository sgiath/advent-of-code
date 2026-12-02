defmodule AdventOfCode.Year2019.Day07 do
  @moduledoc """
  https://adventofcode.com/2019/day/7
  """
  use AdventOfCode, year: 2019, day: 07

  alias AdventOfCode.Parser
  alias AdventOfCode.Year2019.Intcode

  # =============================================================================================
  # input
  # =============================================================================================

  @impl AdventOfCode
  def test_input do
    """
    3,31,3,32,1002,32,10,32,1001,31,-2,31,1007,31,0,33,1002,33,7,33,1,33,31,31,1,32,31,31,4,31,99,0,0,0
    """
  end

  # =============================================================================================
  # part 1
  # =============================================================================================

  @impl AdventOfCode
  def part1(input) do
    memory = Parser.intcode(input)

    0..4
    |> Enum.to_list()
    |> permutations()
    |> Enum.map(&run_amplifier_chain(memory, &1))
    |> Enum.max()
  end

  # =============================================================================================
  # part 2
  # =============================================================================================

  @doc """
  Part 2 uses feedback loop mode where amplifiers run concurrently
  """
  @impl AdventOfCode
  def part2(input) do
    memory = Parser.intcode(input)

    5..9
    |> Enum.to_list()
    |> permutations()
    |> Enum.map(&run_feedback_loop(memory, &1))
    |> Enum.max()
  end

  # =============================================================================================
  # utils
  # =============================================================================================

  defp permutations([]), do: [[]]

  defp permutations(list) do
    for(elem <- list, rest <- permutations(list -- [elem]), do: [elem | rest])
  end

  # part 1: Simple chain using functional API - each amplifier runs to completion
  defp run_amplifier_chain(memory, phases) do
    Enum.reduce(phases, 0, fn phase, signal ->
      [output] = Intcode.run_collecting(memory, inputs: [phase, signal])
      output
    end)
  end

  # part 2: Feedback loop requires process-based I/O for concurrent execution
  defp run_feedback_loop(memory, [p1, p2, p3, p4, p5]) do
    pids =
      Enum.map(1..5, fn _ ->
        Intcode.start_link(memory, self(), self())
      end)

    phases = [p1, p2, p3, p4, p5]
    queues = pids |> Enum.zip(Enum.map(phases, &[&1])) |> Map.new()
    queues = Map.update!(queues, hd(pids), &(&1 ++ [0]))
    next = pids |> Enum.zip(tl(pids) ++ [hd(pids)]) |> Map.new()

    Enum.each(pids, &Intcode.run_program_async/1)

    route_feedback(%{
      pids: pids,
      next: next,
      queues: queues,
      waiting: MapSet.new(),
      halted: MapSet.new(),
      last_output: nil,
      final_pid: List.last(pids)
    })
  end

  defp route_feedback(state) do
    if MapSet.size(state.halted) == length(state.pids) do
      state.last_output
    else
      receive_feedback(state)
    end
  end

  defp receive_feedback(state) do
    receive do
      {:intcode_input_request, pid} ->
        pid
        |> deliver_or_wait(state)
        |> route_feedback()

      {:intcode_output, from, value} ->
        from
        |> route_output(value, state)
        |> route_feedback()

      {:intcode_halt, pid} ->
        route_feedback(%{state | halted: MapSet.put(state.halted, pid)})

      {:intcode_error, pid, reason} ->
        raise "Intcode amplifier #{inspect(pid)} failed: #{inspect(reason)}"
    end
  end

  defp deliver_or_wait(pid, state) do
    case Map.fetch!(state.queues, pid) do
      [value | rest] ->
        Intcode.send_input(pid, value)

        %{
          state
          | queues: Map.put(state.queues, pid, rest),
            waiting: MapSet.delete(state.waiting, pid)
        }

      [] ->
        %{state | waiting: MapSet.put(state.waiting, pid)}
    end
  end

  defp route_output(from, value, state) do
    to = Map.fetch!(state.next, from)
    state = if from == state.final_pid, do: %{state | last_output: value}, else: state

    if MapSet.member?(state.waiting, to) do
      Intcode.send_input(to, value)
      %{state | waiting: MapSet.delete(state.waiting, to)}
    else
      %{state | queues: Map.update!(state.queues, to, &(&1 ++ [value]))}
    end
  end
end
