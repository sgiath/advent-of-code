# Intcode Architecture

The Intcode interpreter is split into one deterministic machine and thin I/O
adapters.

## Core Modules

- `AdventOfCode.Year2019.Intcode.Memory` is the only memory boundary. It returns
  tagged `{:ok, value}` / `{:error, reason}` tuples, reads missing non-negative
  addresses as `0`, and rejects negative addresses before they can reach
  `:array`.
- `AdventOfCode.Year2019.Intcode.Instruction` decodes the raw instruction at the
  current pointer into local execution facts: opcode, instruction size, resolved
  read values, and resolved write addresses. Immediate-mode write parameters are
  invalid.
- `AdventOfCode.Year2019.Intcode.Machine` owns fetch, decode, execute, status,
  and terminal errors. It returns events (`{:input, address}`,
  `{:output, value}`, and `:halt`) for adapters to handle.
- `AdventOfCode.Year2019.Intcode.Telemetry` owns diagnostic event names and
  attachment helpers. `Intcode.Telemetry.Logger` is an optional observer.

Machine state contains only durable registers:

- `memory`
- `instruction_pointer`
- `relative_base`
- `status`
- `error`

Decoded instruction cache fields and adapter I/O fields are intentionally not
stored in public machine state.

## Adapters

`AdventOfCode.Year2019.Intcode` exposes three adapters:

- `run/2`, `run_collecting/2`, and `run_and_get_result/2` use a functional input
  list and collect outputs.
- `run_with_io/2` calls user-provided input and output callbacks.
- `start_link/3`, `run_program/1`, and `run_program_async/1` run a GenServer
  process adapter.

Adapters react to machine events. The machine never calls callbacks, sends
process messages, or blocks waiting for process input.

## Structured Errors

Machine execution errors transition state to `status: :errored` and set
`error`:

- `{:invalid_instruction_pointer, pointer}`
- `{:invalid_address, address}`
- `{:invalid_opcode, opcode, raw_instruction, instruction_pointer}`
- `{:invalid_parameter_mode, mode, parameter_index, raw_instruction, instruction_pointer}`
- `{:invalid_input, value}`

Adapter errors stay at the adapter boundary unless the process adapter exposes a
queryable machine after failure. Process adapter failures use `Machine.fail/2`
so `get_state/1` and `finished?/1` remain coherent.

Functional input exhaustion returns `{:error, :input_exhausted}`. Callback
exceptions return `{:error, {:callback_failed, kind, exception}}`.

## Process Protocol

Owned process messages are:

```elixir
{:intcode_input_request, machine_pid}
{:intcode_input, value}
{:intcode_output, machine_pid, value}
{:intcode_halt, machine_pid}
{:intcode_error, machine_pid, reason}
```

Use `Intcode.send_input/2` to deliver process input. Raw integers,
`{:output, value}`, and `:halt` are not input protocol messages and are ignored.

`run_program/1` returns when the machine is waiting for input, halted, or
errored. A waiting process sends one input request to its configured input pid
and does not send duplicate requests when run again while still waiting.

Output, halt, and error notifications are fanned out to configured output pids.
Empty output fan-out is valid. Terminal notifications are emitted only once.

## Day 07 Feedback Routing

Day 07 feedback mode routes all amplifier I/O through the Day 07 process:

- Each amplifier sends `{:intcode_input_request, pid}` when it needs input.
- Phase settings are queued as the first input for each amplifier.
- The initial signal `0` is queued as amplifier 1's second input.
- `{:intcode_output, from, value}` is routed to the next amplifier immediately
  when it is waiting, or queued until the next input request.
- The final thruster signal is the last output observed from amplifier 5 before
  all five amplifiers send `{:intcode_halt, pid}`.

This keeps feedback routing explicit and avoids depending on raw process
messages as implicit input.

## Telemetry

Machine diagnostics emit under:

```elixir
[:advent_of_code, :intcode, :machine, ...]
```

Events cover step start/stop/error, run-until-event start/stop/error, input
waiting/provided/error, API guard errors, output, and halt. Metadata includes
low-cardinality machine diagnostics such as status, instruction pointer,
relative base, raw instruction when available, opcode, instruction size,
resolved reads, resolved writes, and error reasons.

Telemetry is non-semantic. Attached handlers observe execution but do not change
machine results.
