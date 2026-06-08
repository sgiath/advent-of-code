defmodule AdventOfCode.Year2019.Intcode do
  @moduledoc """
  Intcode interpreter for Advent of Code 2019.

  This module is the public facade for the Intcode runtime. Puzzle solutions
  should normally call functions from this module instead of reaching into
  `Intcode.Machine`, `Intcode.Instruction`, or `Intcode.Memory` directly.

  ## Using It In Solutions

  For programs with no meaningful I/O, use `run_and_get_result/2` when the
  puzzle asks for memory address `0` after halt:

      memory
      |> Intcode.run_and_get_result()

  For programs that consume a fixed list of inputs and produce outputs, use
  `run_collecting/2`:

      outputs = Intcode.run_collecting(memory, inputs: [phase, signal])

  Use `run/2` when the final machine state matters as well as the output list:

      {:ok, outputs, state} = Intcode.run(memory, inputs: [1])

      if state.status == :halted do
        outputs
      end

  Use `run_with_io/2` when input or output needs to be computed dynamically but
  still fits a synchronous call:

      Intcode.run_with_io(memory,
        input_fn: fn -> next_input.() end,
        output_fn: fn value -> send(parent, {:diagnostic, value}) end
      )

  Use the process adapter for feedback loops or concurrent routing. The process
  never blocks inside a receive waiting for input. `run_program/1` or
  `run_program_async/1` runs until the machine asks for input, halts, or errors.
  Deliver input only after an owned input request:

      pid = Intcode.start_link(memory, self(), self())
      Intcode.run_program_async(pid)

      receive do
        {:intcode_input_request, ^pid} ->
          Intcode.send_input(pid, 42)

        {:intcode_output, ^pid, value} ->
          value

        {:intcode_halt, ^pid} ->
          :halted

        {:intcode_error, ^pid, reason} ->
          raise "Intcode failed: \#{inspect(reason)}"
      end

  Public process messages are:

    * `{:intcode_input_request, machine_pid}`
    * `{:intcode_input, value}` via `send_input/2`
    * `{:intcode_output, machine_pid, value}`
    * `{:intcode_halt, machine_pid}`
    * `{:intcode_error, machine_pid, reason}`

  Raw integers, `{:output, value}`, and `:halt` are not input protocol messages.

  ## Error Boundaries

  `run/2` returns `{:ok, outputs, state}` or `{:error, reason}`.
  `run_collecting/2` and `run_and_get_result/2` raise on `{:error, reason}` for
  callers that want the compact puzzle-solution shape.

  Functional input exhaustion is an adapter error:

      {:error, :input_exhausted}

  Machine execution errors are structured and terminal in machine state:

    * `{:invalid_instruction_pointer, pointer}`
    * `{:invalid_address, address}`
    * `{:invalid_opcode, opcode, raw_instruction, instruction_pointer}`
    * `{:invalid_parameter_mode, mode, parameter_index, raw_instruction, instruction_pointer}`
    * `{:invalid_input, value}`

  Callback exceptions are returned as `{:callback_failed, kind, exception}`.
  Process adapter failures that leave a queryable process behind transition the
  stored machine to `status: :errored`, so `get_state/1` and `finished?/1` stay
  coherent.

  ## Internal Architecture

  The runtime is split into one deterministic core machine and thin I/O
  adapters:

    * `Intcode.Machine` owns fetch, decode, execute, status transitions, and
      structured machine errors.
    * `Intcode.Instruction` is a short-lived decoded value. It resolves read
      parameters to values and write parameters to addresses for the current
      step only.
    * `Intcode.Memory` is the only memory boundary. It reads sparse
      non-negative addresses as `0` and rejects negative addresses before they
      can reach `:array`.
    * `Intcode.State` stores only durable registers: memory, instruction
      pointer, relative base, status, and error.
    * `Intcode.Telemetry` emits diagnostic machine events. Handlers observe
      execution but do not change semantics.

  The machine returns events instead of doing I/O itself:

    * `{:input, address}`
    * `{:output, value}`
    * `:halt`

  Functional, callback, and process execution are adapters around those events.
  That keeps instruction semantics in one place and keeps side effects at the
  public API boundary.

  Input is intentionally two-step inside the core. `Machine.step/1` returns an
  input event with `status: :waiting_input` and leaves the instruction pointer
  on the input instruction. `Machine.provide_input/2` re-decodes that input
  instruction, writes the value, advances the pointer, and resumes with
  `status: :ready`. This avoids storing adapter-owned input addresses in durable
  state.

  Halted and errored states are terminal and idempotent. A halted machine keeps
  its instruction pointer on the halt instruction. A failed machine keeps memory,
  instruction pointer, and relative base unchanged from before the failed
  transition, while setting `status: :errored` and `error: reason`.
  """

  use GenServer

  require Logger

  alias __MODULE__.IO, as: IntcodeIO
  alias __MODULE__.Machine
  alias __MODULE__.Memory
  alias __MODULE__.State

  @type adapter_state :: %{
          machine: State.t(),
          input_pid: pid() | nil,
          output_pids: [pid()],
          terminal_notified?: boolean()
        }

  @spec run([integer()], keyword()) :: {:ok, [integer()], State.t()} | {:error, term()}
  def run(memory, opts \\ []) do
    inputs = Keyword.get(opts, :inputs, [])

    memory
    |> Machine.new()
    |> run_functional(inputs, [])
  end

  @spec run_collecting([integer()], keyword()) :: [integer()]
  def run_collecting(memory, opts \\ []) do
    case run(memory, opts) do
      {:ok, outputs, _state} -> outputs
      {:error, reason} -> raise "Intcode execution failed: #{inspect(reason)}"
    end
  end

  @spec run_and_get_result([integer()], keyword()) :: integer()
  def run_and_get_result(memory, opts \\ []) do
    case run(memory, opts) do
      {:ok, _outputs, %State{memory: final_memory}} -> Memory.fetch!(final_memory, 0)
      {:error, reason} -> raise "Intcode execution failed: #{inspect(reason)}"
    end
  end

  @spec run_with_io([integer()], keyword()) :: {:ok, State.t()} | {:error, term()}
  def run_with_io(memory, opts \\ []) do
    input_fn = Keyword.get(opts, :input_fn, fn -> raise "No input function provided" end)
    output_fn = Keyword.get(opts, :output_fn, fn _value -> :ok end)

    memory
    |> Machine.new()
    |> run_callback(input_fn, output_fn)
  end

  @spec start_link([integer()], pid() | nil, pid() | nil) :: pid()
  def start_link(memory, input \\ nil, output \\ nil) do
    start_link(memory, input, output, [])
  end

  @spec start_link([integer()], pid() | nil, pid() | nil, keyword()) :: pid()
  def start_link(memory, input, output, _opts) do
    {:ok, pid} = GenServer.start_link(__MODULE__, {memory, input, output})
    pid
  end

  @spec send_input(pid(), term()) :: :ok
  def send_input(pid, value) do
    send(pid, IntcodeIO.input(value))
    :ok
  end

  @spec run_program_async(pid()) :: :ok
  def run_program_async(pid), do: GenServer.cast(pid, :run_program)

  @spec run_program(pid()) :: State.t()
  def run_program(pid), do: GenServer.call(pid, :run_program)

  @spec finished?(pid()) :: boolean()
  def finished?(pid), do: GenServer.call(pid, :finished?)

  @spec get_state(pid()) :: State.t()
  def get_state(pid), do: GenServer.call(pid, :get_state)

  @spec add_output(pid(), pid()) :: :ok
  def add_output(pid, output), do: GenServer.cast(pid, {:add_output, output})

  @impl GenServer
  def init({memory, input, output}) do
    {:ok,
     %{
       machine: Machine.new(memory),
       input_pid: input,
       output_pids: normalize_outputs(output),
       terminal_notified?: false
     }}
  end

  @impl GenServer
  def handle_cast(:run_program, adapter) do
    {:noreply, run_process_machine(adapter)}
  end

  def handle_cast({:add_output, output}, adapter) when is_pid(output) do
    {:noreply, %{adapter | output_pids: adapter.output_pids ++ [output]}}
  end

  def handle_cast({:add_output, output}, adapter) do
    Logger.warning("ignoring invalid Intcode output recipient",
      machine_pid: inspect(self()),
      recipient: inspect(output)
    )

    {:noreply, adapter}
  end

  @impl GenServer
  def handle_call(:finished?, _from, %{machine: %State{status: status}} = adapter) do
    {:reply, status in [:halted, :errored], adapter}
  end

  def handle_call(:get_state, _from, adapter) do
    {:reply, adapter.machine, adapter}
  end

  def handle_call(:run_program, _from, adapter) do
    adapter = run_process_machine(adapter)
    {:reply, adapter.machine, adapter}
  end

  @impl GenServer
  def handle_info({:intcode_input, value}, %{machine: %State{status: :waiting_input}} = adapter) do
    {:noreply, provide_process_input(adapter, value)}
  end

  def handle_info({:intcode_input, value}, adapter) do
    Logger.warning("ignoring stale Intcode input",
      machine_pid: inspect(self()),
      status: adapter.machine.status,
      value: inspect(value)
    )

    {:noreply, adapter}
  end

  def handle_info(message, adapter) do
    Logger.warning("ignoring invalid Intcode process message",
      machine_pid: inspect(self()),
      status: adapter.machine.status,
      message: inspect(message)
    )

    {:noreply, adapter}
  end

  defp run_functional(%State{} = state, inputs, outputs) do
    case Machine.run_until_event(state) do
      {:ok, :halt, final_state} ->
        {:ok, Enum.reverse(outputs), final_state}

      {:ok, {:output, value}, next_state} ->
        run_functional(next_state, inputs, [value | outputs])

      {:ok, {:input, _address}, waiting_state} ->
        provide_functional_input(waiting_state, inputs, outputs)

      {:error, reason, errored_state} ->
        log_machine_error(:functional, reason, errored_state)
        {:error, reason}
    end
  end

  defp provide_functional_input(_state, [], _outputs), do: {:error, :input_exhausted}

  defp provide_functional_input(state, [input | rest], outputs) do
    case Machine.provide_input(state, input) do
      {:ok, next_state} ->
        run_functional(next_state, rest, outputs)

      {:error, reason, errored_state} ->
        log_machine_error(:functional, reason, errored_state)
        {:error, reason}
    end
  end

  defp run_callback(%State{} = state, input_fn, output_fn) do
    case Machine.run_until_event(state) do
      {:ok, :halt, final_state} ->
        {:ok, final_state}

      {:ok, {:output, value}, next_state} ->
        with :ok <- call_output(output_fn, value, next_state) do
          run_callback(next_state, input_fn, output_fn)
        end

      {:ok, {:input, _address}, waiting_state} ->
        with {:ok, input} <- call_input(input_fn, waiting_state),
             {:ok, next_state} <- provide_callback_input(waiting_state, input) do
          run_callback(next_state, input_fn, output_fn)
        end

      {:error, reason, errored_state} ->
        log_machine_error(:callback, reason, errored_state)
        {:error, reason}
    end
  end

  defp call_input(input_fn, state) do
    {:ok, input_fn.()}
  rescue
    exception ->
      log_callback_error(:input, exception, __STACKTRACE__, state)
      {:error, {:callback_failed, :input, exception}}
  end

  defp call_output(output_fn, value, state) do
    output_fn.(value)
    :ok
  rescue
    exception ->
      log_callback_error(:output, exception, __STACKTRACE__, state)
      {:error, {:callback_failed, :output, exception}}
  end

  defp provide_callback_input(state, input) do
    case Machine.provide_input(state, input) do
      {:ok, next_state} ->
        {:ok, next_state}

      {:error, reason, errored_state} ->
        log_machine_error(:callback, reason, errored_state)
        {:error, reason}
    end
  end

  defp run_process_machine(%{machine: %State{status: status}} = adapter)
       when status in [:halted, :errored] do
    notify_terminal(adapter)
  end

  defp run_process_machine(adapter) do
    previous_status = adapter.machine.status

    case Machine.run_until_event(adapter.machine) do
      {:ok, {:input, _address}, waiting_machine} ->
        adapter = %{adapter | machine: waiting_machine}

        cond do
          is_nil(adapter.input_pid) ->
            fail_missing_input(adapter)

          previous_status == :waiting_input ->
            adapter

          true ->
            send(adapter.input_pid, IntcodeIO.input_request(self()))
            adapter
        end

      {:ok, {:output, value}, next_machine} ->
        adapter
        |> Map.put(:machine, next_machine)
        |> fan_out_output(value)
        |> run_process_machine()

      {:ok, :halt, halted_machine} ->
        %{adapter | machine: halted_machine}
        |> notify_terminal()

      {:error, reason, errored_machine} ->
        log_machine_error(:process, reason, errored_machine)

        %{adapter | machine: errored_machine}
        |> notify_terminal()
    end
  end

  defp provide_process_input(adapter, value) do
    case Machine.provide_input(adapter.machine, value) do
      {:ok, next_machine} ->
        %{adapter | machine: next_machine}
        |> run_process_machine()

      {:error, reason, errored_machine} ->
        log_machine_error(:process_input, reason, errored_machine)

        %{adapter | machine: errored_machine}
        |> notify_terminal()
    end
  end

  defp fail_missing_input(adapter) do
    reason = {:invalid_process_io, {:missing_input_pid, self()}}

    Logger.error("Intcode process missing input recipient",
      machine_pid: inspect(self()),
      reason: inspect(reason)
    )

    %{adapter | machine: Machine.fail(adapter.machine, reason)}
    |> notify_terminal()
  end

  defp fan_out_output(adapter, value) do
    Enum.each(adapter.output_pids, &send(&1, IntcodeIO.output(self(), value)))
    adapter
  end

  defp notify_terminal(%{terminal_notified?: true} = adapter), do: adapter

  defp notify_terminal(%{machine: %State{status: :halted}} = adapter) do
    Enum.each(adapter.output_pids, &send(&1, IntcodeIO.halt(self())))
    %{adapter | terminal_notified?: true}
  end

  defp notify_terminal(%{machine: %State{status: :errored, error: reason}} = adapter) do
    Enum.each(adapter.output_pids, &send(&1, IntcodeIO.error(self(), reason)))
    %{adapter | terminal_notified?: true}
  end

  defp notify_terminal(adapter), do: adapter

  defp normalize_outputs(nil), do: []
  defp normalize_outputs(output) when is_pid(output), do: [output]
  defp normalize_outputs(outputs) when is_list(outputs), do: Enum.filter(outputs, &is_pid/1)
  defp normalize_outputs(_output), do: []

  defp log_machine_error(context, reason, %State{} = state) do
    Logger.error("Intcode machine error",
      context: context,
      reason: inspect(reason),
      status: state.status,
      instruction_pointer: state.instruction_pointer,
      relative_base: state.relative_base
    )
  end

  defp log_callback_error(kind, exception, stacktrace, %State{} = state) do
    Logger.error("Intcode callback failed",
      callback: kind,
      status: state.status,
      instruction_pointer: state.instruction_pointer,
      exception: Exception.format(:error, exception, stacktrace)
    )
  end
end
