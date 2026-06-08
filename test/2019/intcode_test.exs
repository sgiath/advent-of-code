defmodule AdventOfCode.Year2019.Intcode.Test do
  use ExUnit.Case, async: true

  alias AdventOfCode.Year2019.Intcode

  test "running a halted GenServer machine is idempotent" do
    pid = Intcode.start_link([99], self(), self())

    assert %{opcode: :halt} = Intcode.run_program(pid)
    assert Intcode.finished?(pid)
    assert %{opcode: :halt} = Intcode.run_program(pid)

    Intcode.run_program_async(pid)

    assert %{opcode: :halt} = Intcode.get_state(pid)
    assert Process.alive?(pid)
  end

  test "process input ignores halt control messages" do
    pid = Intcode.start_link([3, 0, 4, 0, 99], self(), self())

    Intcode.run_program_async(pid)

    assert_receive :input, 1_000

    send(pid, :halt)
    send(pid, 7)

    assert_receive {:output, 7}, 1_000
    assert_receive :halt, 1_000
    refute_received {:output, :halt}
  end

  test "halted functional state does not expose stale decoded arguments" do
    {:ok, [], state} = Intcode.run([1, 0, 0, 0, 99])

    assert state.opcode == :halt

    assert state.arg1 == nil
    assert state.arg1_value == nil
    assert state.arg1_mode == nil

    assert state.arg2 == nil
    assert state.arg2_value == nil
    assert state.arg2_mode == nil

    assert state.arg3 == nil
    assert state.arg3_value == nil
    assert state.arg3_mode == nil
  end
end
