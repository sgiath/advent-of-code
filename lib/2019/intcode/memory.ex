defmodule AdventOfCode.Year2019.Intcode.Memory do
  @moduledoc false

  @type memory() :: :array.array(integer())
  @type fetch_result :: {:ok, integer()} | {:error, {:invalid_address, integer()}}
  @type store_result :: {:ok, memory()} | {:error, {:invalid_address, integer()}}

  @spec new([integer()]) :: memory()
  def new(values), do: :array.from_list(values)

  @spec fetch(memory(), integer()) :: fetch_result()
  def fetch(_memory, address) when address < 0 do
    {:error, {:invalid_address, address}}
  end

  def fetch(memory, address) do
    {:ok, normalize(:array.get(address, memory))}
  end

  @spec fetch!(memory(), integer()) :: integer()
  def fetch!(memory, address) do
    case fetch(memory, address) do
      {:ok, value} -> value
      {:error, reason} -> raise ArgumentError, "invalid Intcode memory fetch: #{inspect(reason)}"
    end
  end

  @spec store(memory(), integer(), integer()) :: store_result()
  def store(_memory, address, _value) when address < 0 do
    {:error, {:invalid_address, address}}
  end

  def store(memory, address, value) do
    {:ok, :array.set(address, value, memory)}
  end

  defp normalize(:undefined), do: 0
  defp normalize(value), do: value
end
