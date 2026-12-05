defmodule AdventOfCode.Year2026.Day04.Visualization.Draw do
  @moduledoc """
  Drawing primitives shared by the Day 4 views: barcode tiles and rows of equally wide cells.
  Everything returns chardata whose only escape sequences are SGR colors, so the visible width
  of a line is its length without them.
  """

  import AdventOfCode.Animation.Text, only: [mid: 1, red: 1, green: 1]

  # Every row starts with a label of this width, so the cells of all rows line up.
  @label 10

  # 24-bit colors of the six barcode colors; unreadable positions get a neutral gray.
  @colors %{
    ?r => {226, 93, 82},
    ?o => {232, 150, 70},
    ?y => {235, 205, 85},
    ?g => {74, 222, 128},
    ?b => {91, 138, 198},
    ?v => {170, 120, 230}
  }

  @doc """
  The widest cell at which `count` cells fit next to the label in `columns`, or `nil` when even
  the narrowest does not fit. A cell is a tile plus the gap to the next one: 3 + 1, 1 + 1 or 1 + 0.
  """
  def cell_width(count, columns), do: Enum.find([4, 2, 1], &(@label + count * &1 <= columns))

  def max_cells(columns), do: columns - @label

  def row(label, cells), do: [mid(String.pad_trailing(label, @label)), cells]

  @doc """
  One barcode position: `char` on its color. `lit?` separates the positions a step is about from
  the dimmed rest. `?*` stands for "any color" in printer instructions.
  """
  def tile(w, char, lit?)

  # A long barcode puts thousands of tiles into every frame, so each tile is a constant built
  # when the module is compiled.
  for char <- ~c"roygbv?*", lit? <- [true, false], w <- [1, 2, 4] do
    {{br, bg, bb}, {fr, fg, fb}} =
      case {@colors[char], lit?} do
        {nil, true} ->
          {{64, 64, 72}, {205, 205, 212}}

        {nil, false} ->
          {{26, 26, 30}, {96, 96, 104}}

        {color, true} ->
          {color, {10, 10, 10}}

        {{r, g, b}, false} ->
          {{round(r * 0.22), round(g * 0.22), round(b * 0.22)}, {round(r * 0.7), round(g * 0.7), round(b * 0.7)}}
      end

    # A cell is the tile and the gap to the next one: 3 + 1, 1 + 1 or 1 + 0 columns.
    text = if w == 4, do: " #{<<char>>} ", else: <<char>>
    gap = if w == 1, do: "", else: " "
    tile = "\e[48;2;#{br};#{bg};#{bb}m\e[38;2;#{fr};#{fg};#{fb}m#{text}\e[0m#{gap}"

    def tile(unquote(w), unquote(char), unquote(lit?)), do: unquote(tile)
  end

  @doc "A cell without a tile: `text` is one visible character placed where a tile has its letter."
  def mark(4, text), do: [" ", text, "  "]
  def mark(2, text), do: [text, " "]
  def mark(1, text), do: [text]

  def blank(w), do: String.duplicate(" ", w)

  @doc "`count` cells that are blank except for `text` at the given `positions`."
  def marks(w, count, positions, text) do
    for i <- 0..(count - 1)//1, do: if(i in positions, do: mark(w, text), else: blank(w))
  end

  @doc """
  Index labels for the `count` cells that start at index `first`. Wide cells are all numbered;
  narrow ones have no room for that and only get every tenth index, which starts at its own cell.
  """
  def numbers(w, first \\ 0, count)

  def numbers(4, first, count) do
    mid(
      for i <- first..(first + count - 1)//1 do
        i |> Integer.to_string() |> String.pad_leading(2) |> String.pad_trailing(4)
      end
    )
  end

  def numbers(w, first, count) do
    width = count * w

    (first + Integer.mod(-first, 10))..(first + count - 1)//10
    |> Enum.map(&{(&1 - first) * w, Integer.to_string(&1)})
    # a label that would be cut off at the right edge reads as another index
    |> Enum.filter(fn {offset, label} -> offset + String.length(label) <= width end)
    |> Enum.reduce("", fn {offset, label}, line -> String.pad_trailing(line, offset) <> label end)
    |> String.pad_trailing(width)
    |> mid()
  end

  @doc """
  The candidate lengths tried so far, each with its verdict. When they do not fit in `columns`
  the oldest ones are replaced by an ellipsis.
  """
  def tried(columns, entries) do
    budget = columns - @label - 2

    {shown, _used} =
      entries
      |> Enum.reverse()
      |> Enum.reduce_while({[], 0}, fn {p, verdict}, {shown, used} ->
        number = Integer.to_string(p)
        width = String.length(number) + 4

        if used + width <= budget do
          {:cont, {[[mid(number), " ", verdict(verdict), "  "] | shown], used + width}}
        else
          {:halt, {shown, used}}
        end
      end)

    row("tried", [if(length(shown) < length(entries), do: mid("… "), else: "") | shown])
  end

  defp verdict(:ok), do: green("✓")
  defp verdict(:fail), do: red("✗")
end
