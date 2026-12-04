defmodule Mix.Tasks.AdventOfCode.Bench do
  @shortdoc "Run Benchmark for Advent of Code exercise"
  @moduledoc ~S"""
  Runs solution for particular day of Advent of Code challenge

  ## Command line options

    * `--year / -y <NUM>` - which year to run (default current year)
    * `--day / -d <NUM>` - which day to run (default current day of month)
  """
  use Mix.Task

  alias AdventOfCode.Utils

  @strict [year: :integer, day: :integer]
  @aliases [y: :year, d: :day]

  @impl Mix.Task
  def run(args) do
    Application.ensure_all_started(:advent_of_code)

    {year, day, module} = parse_args(args)

    case Code.ensure_compiled(module) do
      {:module, _} ->
        case module.bench() do
          specs when is_list(specs) -> Enum.each(specs, &do_bench(&1, module))
          spec -> do_bench(spec, module)
        end

      {:error, _} ->
        IO.puts("\n#{IO.ANSI.red()}Year #{year}, day #{day} not implemented!#{IO.ANSI.reset()}")
    end
  end

  def parse_args(args) do
    opts = args |> OptionParser.parse(strict: @strict, aliases: @aliases) |> elem(0)

    year = Keyword.get(opts, :year, Utils.default_year())

    day =
      opts
      |> Keyword.get(:day, Date.utc_today().day)
      |> Integer.to_string()
      |> String.pad_leading(2, "0")

    {year, day, String.to_atom("Elixir.AdventOfCode.Year#{year}.Day#{day}")}
  end

  defp do_bench({config, inputs}, _module) when is_map(config) and is_map(inputs) do
    run_benchee(config, inputs)
  end

  defp do_bench(config, module) when is_map(config) do
    test_inputs = module.test_input()

    inputs =
      if is_list(test_inputs) do
        test_inputs
        |> Enum.with_index()
        |> Map.new(fn {input, index} -> {"small#{index}", input} end)
        |> Map.put("big", module.input())
      else
        %{"small" => test_inputs, "big" => module.input()}
      end

    run_benchee(config, inputs)
  end

  defp run_benchee(config, inputs) do
    IO.puts("\n#{IO.ANSI.yellow()}Running benchmark...#{IO.ANSI.reset()}")

    Benchee.run(
      config,
      time: 10,
      inputs: inputs,
      print: %{
        benchmarking: false,
        configuration: false
      },
      unit_scaling: :smallest
    )
  end
end
