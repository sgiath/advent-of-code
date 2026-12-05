defmodule AdventOfCode.Year2026.Day03.Visualization do
  @moduledoc """
  Terminal animation of the Day 3 corner search (`Day03.part1/1` and `part2/1`), played by
  `mix advent_of_code.visualize`.

  The solution pairs every tree A with the later trees B that can be the next corner clockwise,
  derives the other two corners D and C by turning the step from A to B a quarter right, and
  looks both up. The frames show exactly these pairs, in the order `Day03` visits them.

  A map with at most #{600} such pairs gets a frame per pair. A larger one, like the real input,
  only gets a frame per square found. Which of the two it is depends on the map alone, so a
  resized terminal shows the same frames in a new layout.
  """

  alias AdventOfCode.Animation
  alias AdventOfCode.Animation.Canvas
  alias AdventOfCode.Animation.Text
  alias AdventOfCode.Year2026.Day03

  # a classic 80x24 terminal, where the player keeps two rows for itself
  @min_size {80, 22}
  @detailed 600

  @tree {{30, 96, 54}, "#"}
  @corner_tree {74, 222, 128}
  @a {235, 205, 85}
  @b {91, 138, 198}
  @hit {74, 222, 128}
  @miss {150, 48, 42}
  @edge {52, 52, 62}
  @edge_found {125, 125, 140}

  def frames(input, opts) do
    part = Keyword.fetch!(opts, :part)
    {columns, rows} = Animation.size!(opts, @min_size)

    if opts[:view] not in [nil, "corners"] do
      raise ArgumentError, "unknown view #{inspect(opts[:view])}, expected: corners"
    end

    map = parse(input)
    pairs = pairs(map, part)
    squares = Enum.filter(pairs, &square?(map, &1))

    # The frames repeat the search of the solution; they must find what it finds.
    answer = if part == 1, do: Day03.part1(input), else: Day03.part2(input)

    if length(squares) != answer do
      raise "the animated search found #{length(squares)} squares, Day03 counts #{answer}"
    end

    kind = if part == 1, do: "grid-aligned squares", else: "squares at any rotation"

    ctx = %{
      map: map,
      part: part,
      columns: columns,
      rows: rows,
      total: answer,
      title:
        "2026 day 3 part #{part} · #{kind} · #{Text.count(MapSet.size(map.trees), "tree")} on a #{map.width} x #{map.height} map"
    }

    steps = if length(pairs) <= @detailed, do: detailed(ctx, pairs), else: outline(ctx, squares)
    Stream.concat(steps, [summary(ctx, squares)])
  end

  defp parse(input) do
    lines = String.split(input, "\n", trim: true)
    width = lines |> List.first("") |> byte_size()

    if lines == [] or Enum.any?(lines, &(byte_size(&1) != width or not String.match?(&1, ~r/^[#.]+$/))) do
      raise ArgumentError, "the map has to be a rectangle of # and ."
    end

    # in scan order, which is the sorted `{row, col}` order the search relies on
    trees =
      for {line, row} <- Enum.with_index(lines), {?#, col} <- Enum.with_index(String.to_charlist(line)), do: {row, col}

    %{width: width, height: length(lines), order: trees, trees: MapSet.new(trees)}
  end

  # Every `{a, b}` the solution looks the other two corners up for, in its order: `b` comes after
  # `a` in scan order, is right of it, not further down than the part allows, and leaves room for
  # the bottom corner inside the map (`Day03.count_from_corner/8`).
  defp pairs(map, part), do: pairs(map.order, map.height, part, [])

  defp pairs([], _height, _part, acc), do: acc |> Enum.reverse() |> List.flatten()

  defp pairs([{r1, c1} = a | rest], height, part, acc) do
    max_r2 = if part == 1, do: r1, else: r1 + c1

    found =
      for {r2, c2} = b <- Enum.take_while(rest, fn {r2, _c2} -> r2 <= max_r2 end),
          c2 > c1 and r2 + c2 - c1 < height,
          do: {a, b}

    pairs(rest, height, part, [found | acc])
  end

  # The step from A to B is `dr` down and `dc` right; turned a quarter right it is `dc` down and
  # `dr` left, which leads from A to D and from B to C.
  defp corners({{r1, c1}, {r2, c2}}) do
    {dr, dc} = {r2 - r1, c2 - c1}
    {{r1 + dc, c1 - dr}, {r2 + dc, c2 - dr}}
  end

  defp square?(map, pair) do
    {d, c} = corners(pair)
    MapSet.member?(map.trees, d) and MapSet.member?(map.trees, c)
  end

  # =============================================================================================
  # a frame per pair
  # =============================================================================================

  defp detailed(ctx, pairs) do
    # all pairs together take about a minute at normal speed, a square three times a miss
    hold = 60_000 |> div(max(length(pairs), 1)) |> max(120) |> min(500)

    pairs
    |> Enum.map_reduce({nil, 0}, fn {a, _b} = pair, {previous, found} ->
      found = if square?(ctx.map, pair), do: found + 1, else: found
      {pair_frame(ctx, pair, found, hold, a != previous), {a, found}}
    end)
    |> elem(0)
  end

  defp pair_frame(ctx, {a, b} = pair, found, hold, mark) do
    {{r1, c1}, {r2, c2}} = pair
    {d, c} = corners(pair)
    {dr, dc} = {r2 - r1, c2 - c1}
    d? = MapSet.member?(ctx.map.trees, d)
    c? = MapSet.member?(ctx.map.trees, c)

    verdict =
      case {d?, c?} do
        {true, true} -> Text.green("D and C are both trees: square #{found} of #{ctx.total}")
        {false, true} -> Text.red("D is not a tree: no square")
        {true, false} -> Text.red("C is not a tree: no square")
        {false, false} -> Text.red("neither D nor C is a tree: no square")
      end

    status = [
      Text.hi("A #{at(a)} with B #{at(b)}: B is #{dr} down and #{dc} right of A."),
      Text.hi("A quarter turn right makes that #{dc} down, #{dr} left: D #{at(d)}, C #{at(c)}."),
      verdict
    ]

    marks = %{
      a => {@a, "A"},
      b => {@b, "B"},
      d => {if(d?, do: @hit, else: @miss), "D"},
      c => {if(c?, do: @hit, else: @miss), "C"}
    }

    draw(ctx, status, marks, [{pair, d? and c?}], box([a, b, c, d]), if(d? and c?, do: 3 * hold, else: hold), mark)
  end

  # =============================================================================================
  # a frame per square
  # =============================================================================================

  defp outline(ctx, squares) do
    # all squares together take about a minute at normal speed
    hold = 60_000 |> div(max(length(squares), 1)) |> max(25) |> min(600)

    squares
    |> Stream.with_index(1)
    |> Stream.map(fn {{a, b} = pair, index} ->
      {d, c} = corners(pair)
      {{r1, c1}, {r2, c2}} = pair

      status = [
        Text.green("square #{index} of #{ctx.total}"),
        Text.hi("A #{at(a)}, B #{at(b)}: B is #{r2 - r1} down and #{c2 - c1} right of A."),
        Text.hi("A quarter turn right: D #{at(d)} and C #{at(c)} are trees too.")
      ]

      marks = %{a => {@a, "A"}, b => {@b, "B"}, d => {@hit, "D"}, c => {@hit, "C"}}
      draw(ctx, status, marks, [{pair, true}], box([a, b, c, d]), hold, index == 1)
    end)
  end

  # =============================================================================================
  # drawing
  # =============================================================================================

  defp summary(ctx, squares) do
    corners = for {a, b} = pair <- squares, {d, c} = corners(pair), corner <- [a, b, d, c], into: MapSet.new(), do: corner

    status = [
      Text.hi("Every pair is checked. Highlighted trees are a corner of at least one square."),
      "",
      [Text.hi("Answer: "), Text.green("#{ctx.total} #{if ctx.total == 1, do: "square", else: "squares"}")]
    ]

    marks = Map.new(corners, &{&1, {@corner_tree, "#"}})
    draw(ctx, status, marks, [], nil, 3000, true)
  end

  defp draw(ctx, status, marks, squares, show, hold, mark) do
    Animation.frame(fn -> lines(ctx, status, marks, squares, show) end, hold, mark)
  end

  defp lines(ctx, status, marks, squares, show) do
    %{map: map} = ctx

    edges =
      for {pair, found?} <- squares, cell <- outline_cells(pair), into: %{} do
        {cell, if(found?, do: @edge_found, else: @edge)}
      end

    cell = fn {x, y} ->
      position = {y, x}

      cond do
        marks[position] -> marks[position]
        MapSet.member?(map.trees, position) -> @tree
        edges[position] -> {edges[position], "·"}
        true -> {nil, "·"}
      end
    end

    header =
      [
        Text.hi(ctx.title),
        "",
        Text.mid("Every square has one top corner A (the left one if two are level). The next"),
        Text.mid("corner clockwise, B, is right of A and not above it. The step from A to B,"),
        Text.mid(part_line(ctx.part)),
        ""
      ] ++ status ++ [""]

    room = [columns: ctx.columns, rows: ctx.rows - length(header) - 2, show: show, rank: &rank/1]
    %{zoom: zoom} = Canvas.layout({map.width, map.height}, room)

    legend = [
      "",
      Enum.intersperse(
        [
          Text.legend(@tree, "tree"),
          Text.legend({@a, "A"}, "top corner"),
          Text.legend({@b, "B"}, "next"),
          Text.legend({@hit, "D"}, "tree"),
          Text.legend({@miss, "D"}, "no tree"),
          Text.faint(if(zoom == 1, do: "(row,col)", else: "(row,col) zoom 1:#{zoom}"))
        ],
        "  "
      )
    ]

    header ++ Canvas.draw({map.width, map.height}, cell, room) ++ legend
  end

  defp part_line(1), do: "turned a quarter right, leads to D and C. Part 1 only takes B in the row of A."
  defp part_line(2), do: "turned a quarter right, leads from A to D and from B to C."

  defp at({row, col}), do: "(#{row},#{col})"

  # The box of canvas cells that holds all `corners`. The canvas takes `{x, y}`; the map is
  # addressed as `{row, col}` like the solution.
  defp box(corners) do
    {top, bottom} = corners |> Enum.map(&elem(&1, 0)) |> Enum.min_max()
    {left, right} = corners |> Enum.map(&elem(&1, 1)) |> Enum.min_max()
    {{left, top}, {right, bottom}}
  end

  # When a large map is drawn smaller, a pixel shows the corner or the side of the square behind
  # it rather than a tree.
  defp rank(@tree), do: 1
  defp rank({nil, _glyph}), do: 0
  defp rank({color, "·"}) when color in [@edge, @edge_found], do: 2
  defp rank(_corner), do: 3

  # The cells between the four corners, so that the eye sees the square and not only its corners.
  defp outline_cells({a, b} = pair) do
    {d, c} = corners(pair)
    Enum.flat_map([{a, b}, {b, c}, {c, d}, {d, a}], fn {from, to} -> line(from, to) end) -- [a, b, c, d]
  end

  # Bresenham's line between two cells.
  defp line({r1, c1}, {r2, c2}) do
    steps = max(abs(r2 - r1), abs(c2 - c1))

    for step <- 0..steps//1 do
      {r1 + round((r2 - r1) * step / max(steps, 1)), c1 + round((c2 - c1) * step / max(steps, 1))}
    end
  end
end
