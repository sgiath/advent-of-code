defmodule AdventOfCode.Animation.CanvasTest do
  use ExUnit.Case, async: true

  alias AdventOfCode.Animation.Canvas

  test "draws the grid as large as the room allows" do
    assert %{mode: :big, zoom: 1} = Canvas.layout({5, 5}, columns: 80, rows: 12)
    assert %{mode: :cells, zoom: 1} = Canvas.layout({30, 12}, columns: 80, rows: 12)
    assert %{mode: :pixels, zoom: 1} = Canvas.layout({70, 24}, columns: 80, rows: 12)
    assert %{mode: :pixels, zoom: 3, xs: 0..46, ys: 0..46} = Canvas.layout({141, 141}, columns: 80, rows: 24)
  end

  test "keeps the box to show in view, whatever its size and place" do
    for {columns, rows} <- [{80, 11}, {133, 27}],
        box <- [
          {{0, 0}, {65, 65}},
          {{140, 140}, {140, 140}},
          {{37, 60}, {46, 102}},
          {{60, 0}, {140, 9}},
          {{3, 3}, {4, 5}}
        ] do
      {{x1, y1}, {x2, y2}} = box
      %{mode: :pixels, zoom: zoom, xs: xs, ys: ys} = Canvas.layout({141, 141}, columns: columns, rows: rows, show: box)

      assert div(x1, zoom) in xs and div(x2, zoom) in xs
      assert div(y1, zoom) in ys and div(y2, zoom) in ys
      assert Range.size(xs) <= columns and Range.size(ys) <= rows * 2
      assert xs.first >= 0 and xs.last <= div(140, zoom) and ys.first >= 0 and ys.last <= div(140, zoom)
    end
  end

  test "only asks for cells of the grid and stays within the room" do
    for size <- [{3, 3}, {1, 7}, {9, 1}, {141, 141}, {350, 172}], {columns, rows} <- [{2, 1}, {80, 11}, {133, 27}] do
      {width, height} = size

      cell = fn {x, y} ->
        assert x in 0..(width - 1) and y in 0..(height - 1)
        if rem(x + y, 3) == 0, do: {{200, 150, 70}, "o"}
      end

      lines = Canvas.draw(size, cell, columns: columns, rows: rows)

      widths =
        Enum.map(lines, &(&1 |> IO.chardata_to_string() |> String.replace(~r/\e\[[0-9;]*m/, "") |> String.length()))

      assert length(lines) <= rows
      assert Enum.all?(widths, &(&1 <= columns))
    end
  end
end
