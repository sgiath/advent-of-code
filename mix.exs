defmodule AdventOfCode.MixProject do
  use Mix.Project

  def project do
    [
      app: :advent_of_code,
      version: "2025.12.1",
      elixir: "~> 1.19",
      start_permanent: false,
      deps: deps(),
      aliases: aliases()
    ]
  end

  def cli do
    [preferred_envs: [precommit: :test]]
  end

  def application, do: [extra_applications: [:logger, :eex, :tools]]

  defp deps do
    [
      # used in solutions
      {:flow, "~> 1.2"},
      {:typed_struct, "~> 0.3"},
      {:telemetry, "~> 1.4"},
      {:libgraph, "~> 0.17"},
      {:statistics, "~> 0.6"},
      {:nimble_parsec, "~> 1.4"},

      # fast math
      {:nx, "~> 1.1"},
      {:exla, "~> 1.1"},

      # download inputs
      {:req, "~> 0.7"},

      # benchmarking and testing
      {:benchee, "~> 1.5", only: [:dev, :test]},
      {:lynx, "~> 0.2", only: [:dev, :test]},
      {:styler, "~> 1.12", only: [:dev, :test], runtime: false},
      {:mix_test_watch, "~> 1.4", only: :dev, runtime: false}
    ]
  end

  defp aliases do
    [
      precommit: ["compile --warning-as-errors", "deps.unlock --unused", "format", "test"]
    ]
  end
end
