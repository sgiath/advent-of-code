defmodule AdventOfCode.Year2019.Intcode.IO do
  @moduledoc false

  @spec input_request(pid()) :: {:intcode_input_request, pid()}
  def input_request(machine_pid), do: {:intcode_input_request, machine_pid}

  @spec input(integer()) :: {:intcode_input, integer()}
  def input(value), do: {:intcode_input, value}

  @spec output(pid(), integer()) :: {:intcode_output, pid(), integer()}
  def output(machine_pid, value), do: {:intcode_output, machine_pid, value}

  @spec halt(pid()) :: {:intcode_halt, pid()}
  def halt(machine_pid), do: {:intcode_halt, machine_pid}

  @spec error(pid(), term()) :: {:intcode_error, pid(), term()}
  def error(machine_pid, reason), do: {:intcode_error, machine_pid, reason}
end
