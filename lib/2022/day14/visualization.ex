defmodule AdventOfCode.Year2022.Day14.Visualization do
  @moduledoc """
  Terminal animation of the Day 14 sand simulation, played by `mix advent_of_code.visualize`.

  Every frame is the state after one or more calls of `Day14.step/3`, the step the solution
  itself runs. A cave that fills in a few hundred steps, like the example, gets a frame per step
  with the path the solution keeps. A larger one gets a frame per batch of grains at rest, sized
  so that the whole cave fills in about a thousand frames. Which of the two it is depends on the
  cave alone, so a resized terminal shows the same frames in a new layout.
  """

  alias AdventOfCode.Animation
  alias AdventOfCode.Animation.Canvas
  alias AdventOfCode.Animation.Text
  alias AdventOfCode.Year2022.Day14

  # a classic 80x24 terminal, where the player keeps two rows for itself
  @min_size {80, 22}
  @source {500, 0}

  # A cave whose sand needs more steps than this is shown a batch of grains at a time.
  @detailed 600
  @batches 1000

  @rock {{112, 104, 98}, "#"}
  @sand {{196, 150, 72}, "o"}
  @grain {{255, 232, 140}, "o"}
  @trail {{66, 54, 34}, "·"}
  @spring {{91, 138, 198}, "+"}

  def frames(input, opts) do
    part = Keyword.fetch!(opts, :part)
    {columns, rows} = Animation.size!(opts, @min_size)

    if opts[:view] not in [nil, "sand"] do
      raise ArgumentError, "unknown view #{inspect(opts[:view])}, expected: sand"
    end

    {rocks, lowest} = Day14.parse(input)
    floor = if part == 2, do: lowest + 2
    answer = if part == 1, do: Day14.part1(input), else: Day14.part2(input)

    # Part 2 piles the sand up to a triangle below the source, as wide as twice its height.
    {source_x, _source_y} = @source
    {left, right} = Enum.min_max([source_x | Enum.map(rocks, &elem(&1, 0))])

    {left, right} =
      if floor, do: {min(left, source_x - floor), max(right, source_x + floor)}, else: {left - 1, right + 1}

    ctx = %{
      part: part,
      rocks: rocks,
      lowest: lowest,
      floor: floor,
      answer: answer,
      origin: left,
      size: {right - left + 1, (floor || lowest + 1) + 1},
      columns: columns,
      rows: rows,
      # every grain falls at least one cell and rests once
      batch: if(2 * answer <= @detailed, do: nil, else: ceil(answer / @batches)),
      title:
        "2022 day 14 part #{part} · falling sand · " <>
          if(floor, do: "floor at y #{floor}", else: "lowest rock at y #{lowest}")
    }

    Stream.unfold({rocks, [@source], 0}, &next(ctx, &1))
  end

  # The state is `{world, path, grains at rest}`, or `:done` after the last frame.
  defp next(_ctx, :done), do: nil

  defp next(%{batch: nil} = ctx, {world, path, grains}) do
    if finished?(ctx, path) do
      {finish(ctx, world, path, grains), :done}
    else
      first? = grains == 0 and path == [@source]
      {move, world, path} = Day14.step(world, ctx.floor, path)
      grains = if move == :rest, do: grains + 1, else: grains

      status =
        case move do
          :fall -> "Grain #{grains + 1} falls to #{at(hd(path))}."
          :rest -> "Grain #{grains} is blocked and stays. The next one starts at the path's end."
        end

      hold = if move == :rest, do: 320, else: 110
      {draw(ctx, world, path, grains, [Text.hi(status), ""], hold, first? or move == :rest), {world, path, grains}}
    end
  end

  defp next(ctx, {world, path, grains}) do
    {world, path, rested, finished?} = run(ctx, world, path, grains, grains + ctx.batch)

    if finished? do
      {finish(ctx, world, path, rested), :done}
    else
      status = "#{rested} grains are at rest. One frame is #{Text.count(ctx.batch, "more grain")}."
      hold = 60_000 |> div(ceil(ctx.answer / ctx.batch)) |> max(30) |> min(250)
      {draw(ctx, world, path, rested, [Text.hi(status), ""], hold, grains == 0), {world, path, rested}}
    end
  end

  # Steps until `target` grains are at rest or the sand stops.
  defp run(ctx, world, path, grains, target) do
    cond do
      finished?(ctx, path) ->
        {world, path, grains, true}

      grains == target ->
        {world, path, grains, false}

      true ->
        {move, world, path} = Day14.step(world, ctx.floor, path)
        run(ctx, world, path, if(move == :rest, do: grains + 1, else: grains), target)
    end
  end

  # Part 1 ends when a grain falls past the lowest rock, part 2 when the source itself is taken.
  defp finished?(_ctx, []), do: true
  defp finished?(%{floor: nil, lowest: lowest}, [{_x, y} | _path]), do: y > lowest
  defp finished?(_ctx, _path), do: false

  defp finish(ctx, world, path, grains) do
    # The frames run the solution's own step; they must stop where the solution stops.
    if grains != ctx.answer do
      raise "the animated sand came to rest #{grains} times, Day14 counts #{ctx.answer}"
    end

    reason =
      case ctx.part do
        1 -> "This grain fell below the lowest rock: it and all after it fall forever."
        2 -> "The source is covered: no more sand can come out."
      end

    status = [Text.hi(reason), [Text.hi("Answer: "), Text.green("#{grains} grains at rest")]]
    draw(ctx, world, path, grains, status, 3000, true)
  end

  defp draw(ctx, world, path, grains, status, hold, mark) do
    Animation.frame(fn -> lines(ctx, world, path, grains, status) end, hold, mark)
  end

  defp lines(ctx, world, path, grains, status) do
    %{rocks: rocks, origin: origin, floor: floor} = ctx
    grain = List.first(path)
    trail = MapSet.new(path)

    cell = fn {x, y} ->
      position = {x + origin, y}

      cond do
        position == grain -> @grain
        y == floor or MapSet.member?(rocks, position) -> @rock
        MapSet.member?(world, position) -> @sand
        position == @source -> @spring
        MapSet.member?(trail, position) -> @trail
        true -> nil
      end
    end

    header =
      [
        Text.hi(ctx.title),
        "",
        Text.mid("A grain falls straight down, else down-left, else down-right, and stays where"),
        Text.mid("all three are taken. The solution keeps the path the grain fell along: the"),
        Text.mid("next grain falls the same way, so it starts at the path's end, not at the top."),
        ""
      ] ++ status

    room = [columns: ctx.columns, rows: ctx.rows - length(header) - 3, rank: &rank/1]
    %{zoom: zoom} = Canvas.layout(ctx.size, room)
    scale = if zoom == 1, do: "at rest: #{grains}", else: "1 pixel = #{zoom} x #{zoom} cells"

    legend =
      Enum.intersperse(
        [
          Text.legend(@spring, "source"),
          Text.legend(@rock, "rock"),
          Text.legend(@sand, "at rest"),
          Text.legend(@grain, "falling"),
          Text.legend(@trail, "its path"),
          Text.faint(scale)
        ],
        "  "
      )

    header ++ [""] ++ Canvas.draw(ctx.size, cell, room) ++ ["", legend]
  end

  # When zoomed out, a pixel shows the most telling cell behind it.
  defp rank(@grain), do: 5
  defp rank(@spring), do: 4
  defp rank(@rock), do: 3
  defp rank(@sand), do: 2
  defp rank(@trail), do: 1
  defp rank(nil), do: 0

  defp at({x, y}), do: "(#{x},#{y})"
end
