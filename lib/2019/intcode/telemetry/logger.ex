defmodule AdventOfCode.Year2019.Intcode.Telemetry.Logger do
  @moduledoc false

  alias AdventOfCode.Year2019.Intcode.Telemetry

  require Logger

  @handler_id {__MODULE__, :logger}

  @spec attach() :: :ok | {:error, :already_exists}
  def attach do
    Telemetry.attach_many(@handler_id, &handle_event/4)
  end

  @spec detach() :: :ok | {:error, :not_found}
  def detach, do: Telemetry.detach(@handler_id)

  def handle_event(event, measurements, metadata, _config) do
    Logger.debug("intcode machine telemetry",
      event: Enum.join(event, "."),
      measurements: inspect(measurements),
      metadata: inspect(metadata)
    )
  end
end
