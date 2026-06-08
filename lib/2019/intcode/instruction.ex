defmodule AdventOfCode.Year2019.Intcode.Instruction do
  @moduledoc false
  use TypedStruct

  alias AdventOfCode.Year2019.Intcode.Memory
  alias AdventOfCode.Year2019.Intcode.State

  @type opcode() ::
          :add
          | :multiply
          | :input
          | :output
          | :jump_true
          | :jump_false
          | :less_than
          | :equals
          | :adjust_relative_base
          | :halt

  typedstruct do
    field :opcode, opcode()
    field :size, pos_integer()
    field :reads, [integer()], default: []
    field :writes, [non_neg_integer()], default: []
  end

  @spec decode(State.t()) :: {:ok, t()} | {:error, term()}
  def decode(%State{instruction_pointer: ip}) when ip < 0 do
    {:error, {:invalid_instruction_pointer, ip}}
  end

  def decode(%State{memory: memory, instruction_pointer: ip, relative_base: rb}) do
    with {:ok, raw} <- Memory.fetch(memory, ip),
         {:ok, opcode, params} <- decode_opcode(raw, ip),
         {:ok, reads, writes} <- resolve_params(memory, ip, rb, raw, params) do
      {:ok, %__MODULE__{opcode: opcode, size: length(params) + 1, reads: reads, writes: writes}}
    end
  end

  defp decode_opcode(raw, ip) do
    opcode = rem(raw, 100)

    case opcode do
      1 -> {:ok, :add, [:read, :read, :write]}
      2 -> {:ok, :multiply, [:read, :read, :write]}
      3 -> {:ok, :input, [:write]}
      4 -> {:ok, :output, [:read]}
      5 -> {:ok, :jump_true, [:read, :read]}
      6 -> {:ok, :jump_false, [:read, :read]}
      7 -> {:ok, :less_than, [:read, :read, :write]}
      8 -> {:ok, :equals, [:read, :read, :write]}
      9 -> {:ok, :adjust_relative_base, [:read]}
      99 -> {:ok, :halt, []}
      _ -> {:error, {:invalid_opcode, opcode, raw, ip}}
    end
  end

  defp resolve_params(memory, ip, rb, raw, params) do
    params
    |> Enum.with_index(1)
    |> Enum.reduce_while({:ok, [], []}, fn {kind, index}, {:ok, reads, writes} ->
      mode = mode_at(raw, index)

      case resolve_param(memory, ip, rb, raw, kind, index, mode) do
        {:ok, :read, value} -> {:cont, {:ok, [value | reads], writes}}
        {:ok, :write, address} -> {:cont, {:ok, reads, [address | writes]}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
    |> case do
      {:ok, reads, writes} -> {:ok, Enum.reverse(reads), Enum.reverse(writes)}
      {:error, _} = error -> error
    end
  end

  defp resolve_param(memory, ip, rb, raw, kind, index, mode) do
    with :ok <- validate_mode(kind, mode, index, raw, ip),
         {:ok, param} <- Memory.fetch(memory, ip + index) do
      resolve_value(memory, rb, kind, mode, param)
    end
  end

  defp validate_mode(_kind, mode, index, raw, ip) when mode not in [0, 1, 2] do
    {:error, {:invalid_parameter_mode, mode, index, raw, ip}}
  end

  defp validate_mode(:write, 1, index, raw, ip) do
    {:error, {:invalid_parameter_mode, 1, index, raw, ip}}
  end

  defp validate_mode(_kind, _mode, _index, _raw, _ip), do: :ok

  defp resolve_value(memory, _rb, :read, 0, address) do
    with {:ok, value} <- Memory.fetch(memory, address), do: {:ok, :read, value}
  end

  defp resolve_value(_memory, _rb, :read, 1, value), do: {:ok, :read, value}

  defp resolve_value(memory, rb, :read, 2, offset) do
    with {:ok, value} <- Memory.fetch(memory, rb + offset), do: {:ok, :read, value}
  end

  defp resolve_value(_memory, _rb, :write, 0, address) when address >= 0 do
    {:ok, :write, address}
  end

  defp resolve_value(_memory, rb, :write, 2, offset) when rb + offset >= 0 do
    {:ok, :write, rb + offset}
  end

  defp resolve_value(_memory, rb, :write, 2, offset) do
    {:error, {:invalid_address, rb + offset}}
  end

  defp resolve_value(_memory, _rb, :write, _mode, address) do
    {:error, {:invalid_address, address}}
  end

  defp mode_at(raw, index) do
    raw
    |> div(10 ** (index + 1))
    |> rem(10)
  end
end
