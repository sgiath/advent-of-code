defmodule Mix.Tasks.AdventOfCode.Visualize do
  @shortdoc "Animate the solution of an Advent of Code exercise in the terminal"
  @moduledoc ~S"""
  Plays the terminal animation of a day that implements the optional `c:AdventOfCode.visualize/2`.

  ## Command line options

    * `--year / -y <NUM>` - which year to run (default current year)
    * `--day / -d <NUM>` - which day to run (default current day of month)
    * `--part1` / `--part2` - which part to animate (exactly one)
    * `--test / -t` - use the example input instead of the puzzle input
    * `--input / -i <TEXT>` - use the given text as the input; `\n` separates lines
    * `--view / -v <NAME>` - which of the day's views to play (default the day's first)
    * `--speed / -s <NUM>` - playback speed: 0.25, 0.5, 1 (default), 2, 4, 8 or 16
    * `--paused / -p` - start paused and step through the frames with the keyboard

  ## Keys

    * `space` - pause and resume
    * `→` / `←` (or `l` / `h`) - one frame forward / back
    * `n` - jump to the next section
    * `r` - restart
    * `+` / `-` - faster / slower
    * `q` - quit
  """
  use Mix.Task

  alias AdventOfCode.Animation
  alias AdventOfCode.Utils

  @strict [
    year: :integer,
    day: :integer,
    part1: :boolean,
    part2: :boolean,
    test: :boolean,
    input: :string,
    view: :string,
    speed: :float,
    paused: :boolean
  ]
  @aliases [y: :year, d: :day, t: :test, i: :input, v: :view, s: :speed, p: :paused]

  @impl Mix.Task
  def run(args) do
    Application.ensure_all_started(:advent_of_code)

    {opts, rest, invalid} = OptionParser.parse(args, strict: @strict, aliases: @aliases)
    if rest != [] or invalid != [], do: Mix.raise("Unknown arguments: #{inspect(rest ++ invalid)}")

    year = Keyword.get(opts, :year, Utils.default_year())
    day = opts |> Keyword.get(:day, Date.utc_today().day) |> Integer.to_string() |> String.pad_leading(2, "0")
    module = String.to_atom("Elixir.AdventOfCode.Year#{year}.Day#{day}")

    part =
      case {opts[:part1], opts[:part2]} do
        {true, nil} -> 1
        {nil, true} -> 2
        _other -> Mix.raise("Pass exactly one of --part1 and --part2")
      end

    case Code.ensure_compiled(module) do
      {:module, _} -> :ok
      {:error, _} -> Mix.raise("Year #{year}, day #{day} not implemented!")
    end

    if !function_exported?(module, :visualize, 2) do
      Mix.raise("Year #{year}, day #{day} has no visualization (#{inspect(module)}.visualize/2)")
    end

    input = input(module, part, opts)
    build = fn {columns, rows} -> module.visualize(input, part: part, view: opts[:view], columns: columns, rows: rows) end

    # A day rejects an input or a terminal size it cannot draw with an ArgumentError.
    try do
      Animation.play(build, speed: Keyword.get(opts, :speed, 1.0), paused: Keyword.get(opts, :paused, false))
    rescue
      e in ArgumentError -> Mix.raise(Exception.message(e))
    end
  end

  defp input(module, part, opts) do
    cond do
      opts[:input] -> String.replace(opts[:input], "\\n", "\n")
      opts[:test] -> test_input(module.test_input(), part)
      true -> module.input()
    end
  end

  # A day with different examples per part lists them in the order of the parts.
  defp test_input(inputs, part) when is_list(inputs), do: Enum.at(inputs, part - 1) || List.last(inputs)
  defp test_input(input, _part), do: input
end
