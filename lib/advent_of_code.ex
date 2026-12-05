defmodule AdventOfCode do
  @moduledoc ~S"""
  Behaviour and helper functions for Advent of Code day solutions
  """

  defmacro __using__(opts) do
    year = opts |> Keyword.fetch!(:year) |> Integer.to_string()
    day = opts |> Keyword.fetch!(:day) |> Integer.to_string() |> String.pad_leading(2, "0")
    path = Application.app_dir(:advent_of_code, ["priv", year, "day#{day}.in"])

    quote do
      @behaviour AdventOfCode

      import AdventOfCode.Utils

      @impl AdventOfCode
      def input do
        File.read!(unquote(path))
      end

      @impl AdventOfCode
      def bench, do: %{part1: &part1/1, part2: &part2/1}
      defoverridable bench: 0
    end
  end

  @type bench_spec :: map() | {map(), map()}

  @typedoc """
  One frame of a terminal animation played by `mix advent_of_code.visualize`.

    * `:lines` - the screen from the top, or a function that returns it; every line fits in the
      `:columns` the day was given and its only escape sequences are SGR colors. The player only
      calls the function of a frame it shows, so jumping over frames does not draw them.
    * `:hold` - how long the frame stays up at normal speed, in milliseconds
    * `:mark` - the frame starts a new section the viewer can jump to
  """
  @type frame :: %{
          lines: [IO.chardata()] | (-> [IO.chardata()]),
          hold: non_neg_integer(),
          mark: boolean()
        }

  @callback test_input :: String.t() | [String.t()]
  @callback input :: String.t()
  @callback part1(input :: String.t()) :: output :: any()
  @callback part2(input :: String.t()) :: output :: any()
  @callback bench :: bench_spec() | [bench_spec()]

  @doc """
  Animates the solution of `input` as a lazy stream of frames.

  `opts` holds `:part` (`1` or `2`), `:view` (the name of one of the day's views, `nil` for its
  default) and the terminal size the frames have to fit in as `:columns` and `:rows`. Raises
  `ArgumentError` when the input cannot be drawn with these options.
  """
  @callback visualize(input :: String.t(), opts :: keyword()) :: Enumerable.t(frame())
  @optional_callbacks visualize: 2
end
