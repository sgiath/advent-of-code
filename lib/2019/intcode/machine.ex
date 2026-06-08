defmodule AdventOfCode.Year2019.Intcode.Machine do
  @moduledoc false

  alias AdventOfCode.Year2019.Intcode.Instruction
  alias AdventOfCode.Year2019.Intcode.Memory
  alias AdventOfCode.Year2019.Intcode.State
  alias AdventOfCode.Year2019.Intcode.Telemetry

  @type event ::
          {:input, non_neg_integer()}
          | {:output, integer()}
          | :halt
  @type step_event :: :continue | event()
  @type step_result :: {:ok, step_event(), State.t()} | {:error, term(), State.t()}
  @type event_result :: {:ok, event(), State.t()} | {:error, term(), State.t()}

  @spec new([integer()]) :: State.t()
  def new(memory) do
    %State{memory: Memory.new(memory)}
  end

  @spec step(State.t()) :: step_result()
  def step(%State{} = state) do
    start_time = System.monotonic_time()
    Telemetry.emit(Telemetry.event(:step, :start), %{monotonic_time: start_time}, metadata(state))

    case do_step(state) do
      {:ok, event, next_state, instruction} ->
        emit_event_diagnostic(event, next_state, instruction)

        Telemetry.emit(
          Telemetry.event(:step, :stop),
          Telemetry.duration(start_time),
          metadata(next_state, instruction, %{event: event})
        )

        {:ok, event, next_state}

      {:error, reason, errored_state, instruction} ->
        Telemetry.emit(
          Telemetry.event(:step, :error),
          Telemetry.observation(),
          metadata(errored_state, instruction, %{reason: reason})
        )

        {:error, reason, errored_state}
    end
  end

  @spec run_until_event(State.t()) :: event_result()
  def run_until_event(%State{} = state) do
    start_time = System.monotonic_time()

    Telemetry.emit(
      Telemetry.event(:run_until_event, :start),
      %{monotonic_time: start_time},
      metadata(state)
    )

    case run_event_loop(state) do
      {:ok, event, next_state} ->
        Telemetry.emit(
          Telemetry.event(:run_until_event, :stop),
          Telemetry.duration(start_time),
          metadata(next_state, nil, %{event: event})
        )

        {:ok, event, next_state}

      {:error, reason, errored_state} ->
        Telemetry.emit(
          Telemetry.event(:run_until_event, :error),
          Telemetry.duration(start_time),
          metadata(errored_state, nil, %{reason: reason})
        )

        {:error, reason, errored_state}
    end
  end

  @spec provide_input(State.t(), integer()) :: {:ok, State.t()} | {:error, term(), State.t()}
  def provide_input(%State{status: status} = state, _value) when status != :waiting_input do
    reason = {:not_waiting_for_input, status}

    Telemetry.emit(
      Telemetry.event(:api, :guard_error),
      Telemetry.observation(),
      metadata(state, nil, %{reason: reason})
    )

    {:error, reason, state}
  end

  def provide_input(%State{} = state, value) when not is_integer(value) do
    reason = {:invalid_input, value}
    errored_state = fail(state, reason)

    Telemetry.emit(
      Telemetry.event(:input, :error),
      Telemetry.observation(),
      metadata(errored_state, nil, %{reason: reason})
    )

    {:error, reason, errored_state}
  end

  def provide_input(%State{instruction_pointer: ip, memory: memory} = state, value) do
    case Instruction.decode(state) do
      {:ok, %Instruction{opcode: :input, size: size, writes: [address]} = instruction} ->
        case Memory.store(memory, address, value) do
          {:ok, next_memory} ->
            next_state = %State{
              state
              | memory: next_memory,
                instruction_pointer: ip + size,
                status: :ready,
                error: nil
            }

            Telemetry.emit(
              Telemetry.event(:input, :provided),
              Telemetry.observation(),
              metadata(next_state, instruction)
            )

            {:ok, next_state}

          {:error, reason} ->
            input_error(state, instruction, reason)
        end

      {:ok, instruction} ->
        input_error(state, instruction, {:not_waiting_for_input, state.status})

      {:error, reason} ->
        input_error(state, nil, reason)
    end
  end

  @spec fail(State.t(), term()) :: State.t()
  def fail(%State{status: status} = state, _reason) when status in [:halted, :errored], do: state
  def fail(%State{} = state, reason), do: %State{state | status: :errored, error: reason}

  defp run_event_loop(state) do
    case step(state) do
      {:ok, :continue, next_state} -> run_event_loop(next_state)
      {:ok, event, next_state} -> {:ok, event, next_state}
      {:error, reason, errored_state} -> {:error, reason, errored_state}
    end
  end

  defp do_step(%State{status: :halted} = state), do: {:ok, :halt, state, nil}
  defp do_step(%State{status: :errored, error: reason} = state), do: {:error, reason, state, nil}

  defp do_step(%State{status: :waiting_input} = state) do
    case Instruction.decode(state) do
      {:ok, %Instruction{opcode: :input, writes: [address]} = instruction} ->
        {:ok, {:input, address}, state, instruction}

      {:ok, instruction} ->
        reason = {:not_waiting_for_input, state.status}
        {:error, reason, fail(state, reason), instruction}

      {:error, reason} ->
        {:error, reason, fail(state, reason), nil}
    end
  end

  defp do_step(%State{status: :ready} = state) do
    case Instruction.decode(state) do
      {:ok, instruction} -> execute(state, instruction)
      {:error, reason} -> {:error, reason, fail(state, reason), nil}
    end
  end

  defp execute(%State{} = state, %Instruction{opcode: :halt} = instruction) do
    {:ok, :halt, %State{state | status: :halted, error: nil}, instruction}
  end

  defp execute(%State{} = state, %Instruction{opcode: :input, writes: [address]} = instruction) do
    {:ok, {:input, address}, %State{state | status: :waiting_input, error: nil}, instruction}
  end

  defp execute(
         %State{instruction_pointer: ip} = state,
         %Instruction{
           opcode: :output,
           size: size,
           reads: [value]
         } = instruction
       ) do
    next_state = %State{state | instruction_pointer: ip + size, status: :ready, error: nil}
    {:ok, {:output, value}, next_state, instruction}
  end

  defp execute(
         %State{instruction_pointer: ip} = state,
         %Instruction{
           opcode: :adjust_relative_base,
           size: size,
           reads: [value]
         } = instruction
       ) do
    next_state = %State{
      state
      | instruction_pointer: ip + size,
        relative_base: state.relative_base + value,
        status: :ready,
        error: nil
    }

    {:ok, :continue, next_state, instruction}
  end

  defp execute(%State{} = state, %Instruction{opcode: :jump_true, reads: [test, target]} = instr) do
    jump(state, instr, test != 0, target)
  end

  defp execute(%State{} = state, %Instruction{opcode: :jump_false, reads: [test, target]} = instr) do
    jump(state, instr, test == 0, target)
  end

  defp execute(
         %State{} = state,
         %Instruction{opcode: :add, reads: [a, b], writes: [address]} = instr
       ) do
    store_and_continue(state, instr, address, a + b)
  end

  defp execute(
         %State{} = state,
         %Instruction{
           opcode: :multiply,
           reads: [a, b],
           writes: [address]
         } = instr
       ) do
    store_and_continue(state, instr, address, a * b)
  end

  defp execute(
         %State{} = state,
         %Instruction{
           opcode: :less_than,
           reads: [a, b],
           writes: [address]
         } = instr
       ) do
    store_and_continue(state, instr, address, if(a < b, do: 1, else: 0))
  end

  defp execute(
         %State{} = state,
         %Instruction{
           opcode: :equals,
           reads: [a, b],
           writes: [address]
         } = instr
       ) do
    store_and_continue(state, instr, address, if(a == b, do: 1, else: 0))
  end

  defp jump(%State{instruction_pointer: ip} = state, instruction, false, _target) do
    next_state = %State{
      state
      | instruction_pointer: ip + instruction.size,
        status: :ready,
        error: nil
    }

    {:ok, :continue, next_state, instruction}
  end

  defp jump(state, instruction, true, target) when target < 0 do
    reason = {:invalid_instruction_pointer, target}
    {:error, reason, fail(state, reason), instruction}
  end

  defp jump(%State{} = state, instruction, true, target) do
    next_state = %State{state | instruction_pointer: target, status: :ready, error: nil}
    {:ok, :continue, next_state, instruction}
  end

  defp store_and_continue(
         %State{instruction_pointer: ip, memory: memory} = state,
         instruction,
         address,
         value
       ) do
    case Memory.store(memory, address, value) do
      {:ok, next_memory} ->
        next_state = %State{
          state
          | memory: next_memory,
            instruction_pointer: ip + instruction.size,
            status: :ready,
            error: nil
        }

        {:ok, :continue, next_state, instruction}

      {:error, reason} ->
        {:error, reason, fail(state, reason), instruction}
    end
  end

  defp input_error(state, instruction, reason) do
    errored_state = fail(state, reason)

    Telemetry.emit(
      Telemetry.event(:input, :error),
      Telemetry.observation(),
      metadata(errored_state, instruction, %{reason: reason})
    )

    {:error, reason, errored_state}
  end

  defp emit_event_diagnostic({:input, _address}, state, instruction) do
    Telemetry.emit(
      Telemetry.event(:input, :waiting),
      Telemetry.observation(),
      metadata(state, instruction)
    )
  end

  defp emit_event_diagnostic({:output, value}, state, instruction) do
    Telemetry.emit(
      Telemetry.event(:output, nil),
      Telemetry.observation(),
      metadata(state, instruction, %{output: value})
    )
  end

  defp emit_event_diagnostic(:halt, state, instruction) do
    Telemetry.emit(
      Telemetry.event(:halt, nil),
      Telemetry.observation(),
      metadata(state, instruction)
    )
  end

  defp emit_event_diagnostic(:continue, _state, _instruction), do: :ok

  defp metadata(%State{} = state, instruction \\ nil, extra \\ %{}) do
    state
    |> base_metadata()
    |> maybe_put_raw_instruction(state)
    |> maybe_put_instruction(instruction)
    |> Map.merge(extra)
  end

  defp base_metadata(%State{} = state) do
    %{
      status: state.status,
      instruction_pointer: state.instruction_pointer,
      relative_base: state.relative_base
    }
  end

  defp maybe_put_raw_instruction(metadata, %State{instruction_pointer: ip}) when ip < 0,
    do: metadata

  defp maybe_put_raw_instruction(metadata, %State{memory: memory, instruction_pointer: ip}) do
    case Memory.fetch(memory, ip) do
      {:ok, raw} -> Map.put(metadata, :raw_instruction, raw)
      {:error, _} -> metadata
    end
  end

  defp maybe_put_instruction(metadata, nil), do: metadata

  defp maybe_put_instruction(metadata, %Instruction{} = instruction) do
    Map.merge(metadata, %{
      opcode: instruction.opcode,
      instruction_size: instruction.size,
      reads: instruction.reads,
      writes: instruction.writes
    })
  end
end
