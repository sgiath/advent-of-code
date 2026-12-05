defmodule AdventOfCode.Animation.Canvas do
  @moduledoc """
  Draws a grid of colored cells as lines of a frame.

  A cell is `nil` (nothing there), a color `{r, g, b}`, or `{color, glyph}` with one character
  written on the color (`{nil, glyph}` writes it on the empty background). The grid is drawn as
  large as the space allows:

    * `:big` - 4 columns x 2 rows per cell, for the small grids of the puzzle examples
    * `:cells` - 2 columns x 1 row per cell
    * `:pixels` - half blocks, 1 column x half a row per cell. Cells stay square, but there is no
      room for glyphs.

  A grid that does not fit as pixels either is drawn smaller: every pixel then stands for a block
  of cells and shows the one that `:rank` puts highest. With `:show`, a box of cells that has to
  stay in view, it is only made as small as that box needs and cut to a window around it.
  """

  @type color :: {0..255, 0..255, 0..255}
  @type cell :: nil | color() | {color() | nil, String.t()}

  @reset "\e[0m"

  @doc """
  How a grid of `{width, height}` cells is drawn in `:columns` x `:rows` characters: the `:mode`,
  the cells per pixel side (`:zoom`, 1 unless made smaller) and the ranges of pixels that are
  visible. `:show` is the box `{{x1, y1}, {x2, y2}}` of cells that must be visible, by default
  the whole grid.
  """
  def layout({width, height}, opts) do
    columns = Keyword.fetch!(opts, :columns)
    rows = Keyword.fetch!(opts, :rows)
    {{x1, y1}, {x2, y2}} = Keyword.get(opts, :show) || {{0, 0}, {width - 1, height - 1}}

    cond do
      width * 4 <= columns and height * 2 <= rows ->
        %{mode: :big, zoom: 1, xs: 0..(width - 1), ys: 0..(height - 1)}

      width * 2 <= columns and height <= rows ->
        %{mode: :cells, zoom: 1, xs: 0..(width - 1), ys: 0..(height - 1)}

      true ->
        # the largest scale at which the box fits: a pixel is `zoom` x `zoom` cells
        fits? = fn zoom -> div(x2, zoom) - div(x1, zoom) < columns and div(y2, zoom) - div(y1, zoom) < rows * 2 end
        zoom = Enum.find(Stream.iterate(1, &(&1 + 1)), fits?)

        %{
          mode: :pixels,
          zoom: zoom,
          xs: window(ceil(width / zoom), columns, div(x1, zoom), div(x2, zoom)),
          ys: window(ceil(height / zoom), rows * 2, div(y1, zoom), div(y2, zoom))
        }
    end
  end

  # `room` pixels out of `size`, with the box `from..to` in their middle.
  defp window(size, room, from, to) do
    shown = min(size, room)
    first = (from - div(shown - (to - from + 1), 2)) |> max(0) |> min(size - shown)
    first..(first + shown - 1)
  end

  @doc """
  The lines of the grid. `cell` is called with `{x, y}` for visible cells only. Takes the options
  of `layout/2` and `:rank`, a function from a cell to a number.
  """
  def draw(size, cell, opts) do
    %{mode: mode, zoom: zoom, xs: xs, ys: ys} = layout(size, opts)
    cell = if zoom == 1, do: cell, else: block(cell, size, zoom, Keyword.get(opts, :rank, &rank/1))

    case mode do
      :big ->
        Enum.flat_map(ys, fn y ->
          cells = Enum.map(xs, &cell.({&1, y}))
          [line(Enum.map(cells, &styled(&1, 4))), line(Enum.map(cells, &styled(blank(&1), 4)))]
        end)

      :cells ->
        Enum.map(ys, fn y -> line(Enum.map(xs, &styled(cell.({&1, y}), 2))) end)

      :pixels ->
        ys
        |> Enum.chunk_every(2)
        |> Enum.map(fn pair -> line(Enum.map(xs, &pixels(cell, &1, pair))) end)
    end
  end

  # The cell that stands for the `zoom` x `zoom` block of cells behind one pixel. Blocks at the
  # right and bottom edge are smaller: `cell` is never asked for a position outside the grid.
  defp block(cell, {width, height}, zoom, rank) do
    fn {x, y} ->
      cells =
        for cy <- (y * zoom)..min(y * zoom + zoom - 1, height - 1),
            cx <- (x * zoom)..min(x * zoom + zoom - 1, width - 1),
            do: cell.({cx, cy})

      Enum.max_by(cells, rank)
    end
  end

  defp rank(nil), do: 0
  defp rank({nil, _glyph}), do: 0
  defp rank(_cell), do: 1

  @doc "One cell on its own, as it looks in the `:cells` mode. For legends."
  def sample(cell), do: line([styled(cell, 2)])

  # Adjacent cells of the same colors share one escape sequence, which keeps large frames small.
  defp line(cells) do
    cells
    |> Enum.chunk_by(fn {foreground, background, _text} -> {foreground, background} end)
    |> Enum.map(fn [{foreground, background, _text} | _] = run ->
      case {foreground, background} do
        {nil, nil} -> Enum.map(run, &elem(&1, 2))
        colors -> [sgr(colors), Enum.map(run, &elem(&1, 2)), @reset]
      end
    end)
  end

  defp sgr({foreground, background}), do: [sgr(38, foreground), sgr(48, background)]

  defp sgr(_layer, nil), do: ""
  defp sgr(layer, {r, g, b}), do: "\e[#{layer};2;#{r};#{g};#{b}m"

  # A cell `width` columns wide as `{foreground, background, text}`.
  defp styled(nil, width), do: {nil, nil, String.duplicate(" ", width)}
  defp styled({_r, _g, _b} = color, width), do: {nil, color, String.duplicate(" ", width)}

  defp styled({color, glyph}, width) do
    text = if width == 4, do: " #{glyph}  ", else: "#{glyph} "
    {ink(color), color, text}
  end

  defp blank({color, _glyph}), do: color
  defp blank(cell), do: cell

  # Dark text on light cells, light text on dark ones, faint text on the empty background.
  defp ink(nil), do: {96, 96, 104}
  defp ink({r, g, b}) when r * 3 + g * 6 + b > 1100, do: {10, 10, 10}
  defp ink(_color), do: {235, 235, 240}

  # Two cells above each other in one character: the upper half takes the foreground color, the
  # lower half the background.
  defp pixels(cell, x, [upper | lower]) do
    upper = color(cell.({x, upper}))
    lower = if lower == [], do: nil, else: color(cell.({x, hd(lower)}))

    case {upper, lower} do
      {nil, nil} -> {nil, nil, " "}
      {nil, lower} -> {lower, nil, "▄"}
      {upper, lower} -> {upper, lower, "▀"}
    end
  end

  defp color({color, _glyph}), do: color
  defp color(cell), do: cell
end
