defmodule AdventOfCode.Year2019.Intcode.Test do
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias AdventOfCode.Year2019.Intcode
  alias AdventOfCode.Year2019.Intcode.Instruction
  alias AdventOfCode.Year2019.Intcode.Machine
  alias AdventOfCode.Year2019.Intcode.Memory
  alias AdventOfCode.Year2019.Intcode.State
  alias AdventOfCode.Year2019.Intcode.Telemetry

  describe "public adapters" do
    test "run/2 returns outputs and final machine state" do
      {:ok, [42], state} = Intcode.run([3, 0, 4, 0, 99], inputs: [42])

      assert %State{status: :halted, error: nil, instruction_pointer: 4} = state
      assert Memory.fetch(state.memory, 0) == {:ok, 42}
    end

    test "run_collecting/2 and run_and_get_result/2 keep convenience behavior" do
      assert Intcode.run_collecting([104, 42, 104, 99, 99]) == [42, 99]
      assert Intcode.run_and_get_result([1, 0, 0, 0, 99]) == 2
    end

    test "functional input exhaustion is an adapter error" do
      assert Intcode.run([3, 0, 99]) == {:error, :input_exhausted}
    end

    test "functional non-integer input is rejected before memory write" do
      capture_log(fn ->
        assert Intcode.run([3, 0, 99], inputs: [:bad]) == {:error, {:invalid_input, :bad}}
      end)
    end

    test "run_with_io/2 delegates I/O through callbacks" do
      parent = self()

      assert {:ok, %State{status: :halted}} =
               Intcode.run_with_io([3, 0, 4, 0, 99],
                 input_fn: fn -> 7 end,
                 output_fn: fn value -> send(parent, {:output, value}) end
               )

      assert_receive {:output, 7}
    end

    test "run_with_io/2 catches callback failures" do
      capture_log(fn ->
        assert {:error, {:callback_failed, :input, %RuntimeError{message: "boom"}}} =
                 Intcode.run_with_io([3, 0, 99], input_fn: fn -> raise "boom" end)
      end)
    end
  end

  describe "memory" do
    test "fetches initialized and sparse addresses" do
      memory = Memory.new([11, 22])

      assert Memory.fetch(memory, 0) == {:ok, 11}
      assert Memory.fetch(memory, 1) == {:ok, 22}
      assert Memory.fetch(memory, 20) == {:ok, 0}
    end

    test "stores values and rejects negative addresses without mutating callers" do
      memory = Memory.new([0])

      assert {:ok, updated} = Memory.store(memory, 3, 99)
      assert Memory.fetch(updated, 3) == {:ok, 99}
      assert Memory.fetch(memory, 3) == {:ok, 0}

      assert Memory.fetch(memory, -1) == {:error, {:invalid_address, -1}}
      assert Memory.store(memory, -1, 99) == {:error, {:invalid_address, -1}}
    end
  end

  describe "instruction decoder" do
    test "decodes reads and writes for valid instructions" do
      state = Machine.new([1002, 4, 3, 4, 33])

      assert {:ok, %Instruction{opcode: :multiply, size: 4, reads: [33, 3], writes: [4]}} =
               Instruction.decode(state)
    end

    test "decodes relative parameters" do
      state = %State{Machine.new([204, -1]) | relative_base: 1}

      assert {:ok, %Instruction{opcode: :output, reads: [204], writes: []}} =
               Instruction.decode(state)
    end

    test "returns structured decode errors" do
      assert Instruction.decode(Machine.new([42])) == {:error, {:invalid_opcode, 42, 42, 0}}

      assert Instruction.decode(Machine.new([304, 0])) ==
               {:error, {:invalid_parameter_mode, 3, 1, 304, 0}}
    end

    test "rejects immediate-mode writes intentionally" do
      assert Instruction.decode(Machine.new([103, 0])) ==
               {:error, {:invalid_parameter_mode, 1, 1, 103, 0}}
    end

    test "ignores unused mode digits outside opcode arity" do
      assert {:ok, %Instruction{opcode: :halt, size: 1}} =
               Instruction.decode(Machine.new([11199]))
    end

    test "rejects negative resolved addresses" do
      assert Instruction.decode(Machine.new([4, -1])) == {:error, {:invalid_address, -1}}
      state = %State{Machine.new([203, -2]) | relative_base: 1}
      assert Instruction.decode(state) == {:error, {:invalid_address, -1}}
    end
  end

  describe "machine" do
    test "steps arithmetic and output events" do
      state = Machine.new([1, 0, 0, 0, 104, 7, 99])

      assert {:ok, :continue, state} = Machine.step(state)
      assert Memory.fetch(state.memory, 0) == {:ok, 2}

      assert {:ok, {:output, 7}, state} = Machine.run_until_event(state)
      assert state.instruction_pointer == 6
    end

    test "waits for input without advancing and resumes through provide_input/2" do
      state = Machine.new([3, 0, 4, 0, 99])

      assert {:ok, {:input, 0}, waiting} = Machine.step(state)
      assert %State{status: :waiting_input, instruction_pointer: 0} = waiting
      assert {:ok, {:input, 0}, ^waiting} = Machine.step(waiting)

      assert {:ok, ready} = Machine.provide_input(waiting, 55)
      assert %State{status: :ready, instruction_pointer: 2} = ready
      assert Memory.fetch(ready.memory, 0) == {:ok, 55}
    end

    test "halts at the halt instruction and terminal calls are idempotent" do
      state = Machine.new([99])

      assert {:ok, :halt, halted} = Machine.step(state)
      assert %State{status: :halted, instruction_pointer: 0} = halted
      assert Machine.step(halted) == {:ok, :halt, halted}
      assert Machine.run_until_event(halted) == {:ok, :halt, halted}
    end

    test "execution errors are terminal and atomic" do
      state = Machine.new([42])

      assert {:error, {:invalid_opcode, 42, 42, 0}, errored} = Machine.step(state)
      assert %State{status: :errored, error: {:invalid_opcode, 42, 42, 0}} = errored
      assert errored.instruction_pointer == state.instruction_pointer
      assert errored.memory == state.memory
      assert Machine.step(errored) == {:error, {:invalid_opcode, 42, 42, 0}, errored}
    end

    test "rejects invalid jump targets without moving the pointer" do
      state = Machine.new([1105, 1, -1, 99])

      assert {:error, {:invalid_instruction_pointer, -1}, errored} = Machine.step(state)
      assert errored.instruction_pointer == 0
      assert errored.memory == state.memory
    end

    test "provide_input/2 guard errors do not mutate state" do
      state = Machine.new([99])

      assert Machine.provide_input(state, 1) == {:error, {:not_waiting_for_input, :ready}, state}
    end

    test "non-integer input rejection is atomic" do
      {:ok, {:input, 0}, waiting} = Machine.step(Machine.new([3, 0, 99]))

      assert {:error, {:invalid_input, :bad}, errored} = Machine.provide_input(waiting, :bad)
      assert errored.status == :errored
      assert errored.instruction_pointer == waiting.instruction_pointer
      assert errored.memory == waiting.memory
    end

    test "fail/2 keeps terminal states unchanged" do
      {:ok, :halt, halted} = Machine.step(Machine.new([99]))

      assert Machine.fail(Machine.new([99]), :adapter_failed).status == :errored
      assert Machine.fail(halted, :adapter_failed) == halted
    end
  end

  describe "machine telemetry" do
    test "emits step start, output, and stop metadata" do
      {result, events} = capture_machine_events(fn -> Machine.step(Machine.new([104, 7, 99])) end)

      assert {:ok, {:output, 7}, %State{status: :ready}} = result
      assert event_names(events) == [step_start(), output_event(), step_stop()]

      assert Enum.all?(events, fn {_event, _measurements, metadata} ->
               Map.has_key?(metadata, :status)
             end)
    end

    test "emits run_until_event spans and execution errors" do
      {_result, events} =
        capture_machine_events(fn -> Machine.run_until_event(Machine.new([42])) end)

      assert run_start() in event_names(events)
      assert step_error() in event_names(events)
      assert run_error() in event_names(events)

      assert Enum.any?(events, fn {_event, _measurements, metadata} ->
               metadata[:reason] == {:invalid_opcode, 42, 42, 0}
             end)
    end

    test "emits provide_input success, input error, and guard diagnostics" do
      {:ok, {:input, 0}, waiting} = Machine.step(Machine.new([3, 0, 99]))

      {_result, events} =
        capture_machine_events(fn ->
          Machine.provide_input(waiting, 1)
          Machine.provide_input(waiting, :bad)
          Machine.provide_input(Machine.new([99]), 1)
        end)

      names = event_names(events)
      assert input_provided() in names
      assert input_error() in names
      assert guard_error() in names
    end
  end

  describe "process adapter" do
    test "running a halted GenServer machine is idempotent" do
      pid = Intcode.start_link([99], self(), self())

      assert %State{status: :halted} = Intcode.run_program(pid)
      assert_receive {:intcode_halt, ^pid}
      assert Intcode.finished?(pid)
      assert %State{status: :halted} = Intcode.run_program(pid)

      Intcode.run_program_async(pid)

      assert %State{status: :halted} = Intcode.get_state(pid)
      refute_receive {:intcode_halt, ^pid}, 50
      assert Process.alive?(pid)
    end

    test "process input uses owned messages and ignores raw legacy inputs" do
      pid = Intcode.start_link([3, 0, 4, 0, 99], self(), self())

      capture_log(fn ->
        Intcode.run_program_async(pid)
        assert_receive {:intcode_input_request, ^pid}

        send(pid, :halt)
        send(pid, 7)
        send(pid, {:output, 7})
        refute_receive {:intcode_output, ^pid, 7}, 50

        Intcode.send_input(pid, 7)
        assert_receive {:intcode_output, ^pid, 7}
        assert_receive {:intcode_halt, ^pid}
      end)
    end

    test "waiting process does not duplicate input requests" do
      pid = Intcode.start_link([3, 0, 99], self(), self())

      Intcode.run_program_async(pid)
      assert_receive {:intcode_input_request, ^pid}

      Intcode.run_program_async(pid)
      refute_receive {:intcode_input_request, ^pid}, 50
    end

    test "missing input endpoint becomes queryable process machine error" do
      pid = Intcode.start_link([3, 0, 99], nil, self())

      capture_log(fn ->
        assert %State{status: :errored, error: {:invalid_process_io, {:missing_input_pid, ^pid}}} =
                 Intcode.run_program(pid)
      end)

      assert Intcode.finished?(pid)
      assert_receive {:intcode_error, ^pid, {:invalid_process_io, {:missing_input_pid, ^pid}}}
    end

    test "empty output fan-out is valid" do
      pid = Intcode.start_link([104, 1, 99], self(), nil)

      assert %State{status: :halted} = Intcode.run_program(pid)
      refute_receive {:intcode_output, ^pid, 1}, 50
      refute_receive {:intcode_halt, ^pid}, 50
    end

    test "invalid add_output recipients are ignored and terminal notifications are not replayed" do
      pid = Intcode.start_link([99], self(), self())

      assert %State{status: :halted} = Intcode.run_program(pid)
      assert_receive {:intcode_halt, ^pid}

      capture_log(fn -> Intcode.add_output(pid, :not_a_pid) end)
      Intcode.add_output(pid, self())
      refute_receive {:intcode_halt, ^pid}, 50
    end
  end

  defp capture_machine_events(fun) do
    parent = self()
    handler_id = {__MODULE__, self(), make_ref()}

    :ok = Telemetry.attach_many(handler_id, &__MODULE__.handle_telemetry/4, parent)

    try do
      result = fun.()
      {result, collect_events([])}
    after
      Telemetry.detach(handler_id)
    end
  end

  def handle_telemetry(event, measurements, metadata, parent) do
    send(parent, {:telemetry, event, measurements, metadata})
  end

  defp collect_events(events) do
    receive do
      {:telemetry, event, measurements, metadata} ->
        collect_events([{event, measurements, metadata} | events])
    after
      0 -> Enum.reverse(events)
    end
  end

  defp event_names(events),
    do: Enum.map(events, fn {event, _measurements, _metadata} -> event end)

  defp step_start, do: [:advent_of_code, :intcode, :machine, :step, :start]
  defp step_stop, do: [:advent_of_code, :intcode, :machine, :step, :stop]
  defp step_error, do: [:advent_of_code, :intcode, :machine, :step, :error]
  defp run_start, do: [:advent_of_code, :intcode, :machine, :run_until_event, :start]
  defp run_error, do: [:advent_of_code, :intcode, :machine, :run_until_event, :error]
  defp input_provided, do: [:advent_of_code, :intcode, :machine, :input, :provided]
  defp input_error, do: [:advent_of_code, :intcode, :machine, :input, :error]
  defp guard_error, do: [:advent_of_code, :intcode, :machine, :api, :guard_error]
  defp output_event, do: [:advent_of_code, :intcode, :machine, :output]
end
