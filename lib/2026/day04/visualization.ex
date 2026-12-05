defmodule AdventOfCode.Year2026.Day04.Visualization do
  @moduledoc """
  Terminal animation of the Day 4 solutions, played by `mix advent_of_code.visualize`.

  `frames/2` turns a puzzle input into a lazy stream of `t:AdventOfCode.frame/0`. There is one
  view per solution in `AdventOfCode.Year2026.Day04`:

    * `"scan"` - the residue scan used by `part1/1` and `part2/1`
    * `"fft"` - the conflicting distances behind `part1_fft/1` and `part2_fft/1`

  A barcode of up to 70 colors, which fits in one row of the narrowest supported terminal, is
  animated read by read. The scan view also takes longer ones, such as the real Part 2 input, and
  shows them in less detail through a window that follows the scan. Which of the two a barcode
  gets depends on its length alone, so a resized terminal shows the same frames in a new layout.

  Both views take their answers from the solution and raise if what they draw disagrees with it.
  """

  alias AdventOfCode.Animation
  alias AdventOfCode.Animation.Text
  alias AdventOfCode.Year2026.Day04
  alias AdventOfCode.Year2026.Day04.Visualization.Conflicts
  alias AdventOfCode.Year2026.Day04.Visualization.Draw
  alias AdventOfCode.Year2026.Day04.Visualization.Scan

  @views %{"scan" => {Scan, "residue scan"}, "fft" => {Conflicts, "conflicting distances"}}

  # The explanation lines are written for at least this many columns, and a frame needs this many
  # rows to show some of the wrapped barcode. Both fit a classic 80x24 terminal, where the player
  # keeps two rows for itself.
  @min_columns 80
  @min_rows 22

  # The longest barcode that fits in one row of every supported terminal. Up to this length a
  # barcode is drawn in full and in every view; a longer one only by the scan view, in outline.
  @detailed Draw.max_cells(@min_columns)

  @doc """
  ## Options

    * `:part` - `1` animates every line as its own barcode, `2` the lines joined into one (required)
    * `:view` - `"scan"` (default) or `"fft"`
    * `:columns`, `:rows` - the size of the terminal the frames have to fit in
  """
  def frames(input, opts) do
    part = Keyword.fetch!(opts, :part)
    view = Keyword.get(opts, :view) || "scan"
    {columns, rows} = Animation.size!(opts, {@min_columns, @min_rows})

    {module, label} =
      @views[view] || raise ArgumentError, "unknown view #{inspect(view)}, expected one of: scan, fft"

    barcodes =
      case {part, Day04.parse(input)} do
        {_part, []} -> raise ArgumentError, "the input has no barcodes"
        {1, lines} -> lines
        {2, lines} -> [IO.iodata_to_binary(lines)]
      end

    if invalid = Enum.find(barcodes, &(not String.match?(&1, ~r/^[roygbv?]+$/))) do
      raise ArgumentError,
            "a barcode may only hold r, o, y, g, b, v and ?, got #{inspect(invalid, printable_limit: 40)}"
    end

    longest = barcodes |> Enum.map(&byte_size/1) |> Enum.max()

    if longest > @detailed and module != Scan do
      raise ArgumentError,
            "the #{view} view draws barcodes of up to #{@detailed} colors, got one of #{longest}; " <>
              "the scan view takes longer ones"
    end

    # a barcode longer than a row is drawn with the narrowest cells, as many as fit
    w = Draw.cell_width(longest, columns) || 1

    total = length(barcodes)

    barcodes
    |> Stream.with_index(1)
    |> Stream.transform(0, fn {barcode, idx}, sum ->
      answer = Day04.min_period(barcode)
      n = byte_size(barcode)

      {title, done} =
        case part do
          1 -> {"barcode #{idx} of #{total}", part1_done(idx, total, answer, sum + answer)}
          2 -> {"one barcode of #{Text.count(n, "color")}", [Text.hi("Answer: "), green(answer)]}
        end

      ctx = %{
        barcode: barcode,
        n: n,
        w: w,
        long?: n > @detailed,
        cells: div(Draw.max_cells(columns), w),
        columns: columns,
        rows: rows,
        answer: answer,
        title: "2026 day 4 part #{part} · #{label} · #{title}",
        done: done,
        done_hold: if(idx == total, do: 3000, else: 1800)
      }

      {module.frames(ctx), sum + answer}
    end)
  end

  defp part1_done(idx, total, answer, sum) when idx == total do
    [Text.hi("Barcode #{idx} needs #{answer}. Answer, the sum over all barcodes: "), green(sum)]
  end

  defp part1_done(idx, _total, answer, sum) do
    [Text.hi("Barcode #{idx} needs #{answer}. Sum so far: "), green(sum)]
  end

  defp green(number), do: Text.green(Integer.to_string(number))
end
