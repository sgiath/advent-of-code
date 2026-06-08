defmodule AdventOfCode.Year2019.Intcode.Telemetry do
  @moduledoc false

  @prefix [:advent_of_code, :intcode, :machine]

  @events [
    @prefix ++ [:step, :start],
    @prefix ++ [:step, :stop],
    @prefix ++ [:step, :error],
    @prefix ++ [:run_until_event, :start],
    @prefix ++ [:run_until_event, :stop],
    @prefix ++ [:run_until_event, :error],
    @prefix ++ [:input, :waiting],
    @prefix ++ [:input, :provided],
    @prefix ++ [:input, :error],
    @prefix ++ [:api, :guard_error],
    @prefix ++ [:output],
    @prefix ++ [:halt]
  ]

  @spec events() :: [[atom()]]
  def events, do: @events

  @spec event(atom(), atom() | nil) :: [atom()]
  def event(kind, nil), do: @prefix ++ [kind]
  def event(kind, name), do: @prefix ++ [kind, name]

  @spec attach_many(term(), ([atom()], map(), map(), term() -> term()), term()) ::
          :ok | {:error, :already_exists}
  def attach_many(handler_id, handler, config \\ nil) do
    :telemetry.attach_many(handler_id, @events, handler, config)
  end

  @spec detach(term()) :: :ok | {:error, :not_found}
  def detach(handler_id), do: :telemetry.detach(handler_id)

  @spec emit([atom()], map(), map()) :: :ok
  def emit(event, measurements, metadata) do
    :telemetry.execute(event, measurements, metadata)
  end

  @spec observation() :: %{monotonic_time: integer()}
  def observation do
    %{monotonic_time: System.monotonic_time()}
  end

  @spec duration(integer()) :: %{duration: integer()}
  def duration(start_time) do
    %{duration: System.monotonic_time() - start_time}
  end
end
