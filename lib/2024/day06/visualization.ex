defmodule AdventOfCode.Year2024.Day06.Visualization do
  @moduledoc """
  Terminal animation of the Day 6 guard patrol, played by `mix advent_of_code.visualize`.

  The solution does not move the guard cell by cell. It keeps the obstacles sorted per row and
  per column and jumps from turn to turn, and the frames show these jumps as `Day06.walk/5`
  returns them: one ray per frame in Part 1. Part 2 puts an obstacle on every cell of that walk
  and walks again. With up to #{60} cells to try, like in the example, every such walk is shown
  ray by ray; with more, each walk is one frame. Which of the two it is depends on the map alone,
  so a resized terminal shows the same frames in a new layout.
  """

  alias AdventOfCode.Animation
  alias AdventOfCode.Animation.Canvas
  alias AdventOfCode.Animation.Text
  alias AdventOfCode.Year2024.Day06

  # a classic 80x24 terminal, where the player keeps two rows for itself
  @min_size {80, 22}
  @detailed 60

  @obstacle {{112, 104, 98}, "#"}
  @extra {{240, 130, 50}, "O"}
  @start {{91, 138, 198}, "S"}
  @guard {235, 205, 85}
  @patrol {24, 62, 70}
  @walked {36, 128, 140}
  @ray {120, 226, 236}
  @loop {214, 78, 66}

  @arrows %{up: "^", right: ">", down: "v", left: "<"}
  @steps %{up: {0, -1}, right: {1, 0}, down: {0, 1}, left: {-1, 0}}
  @right %{up: :right, right: :down, down: :left, left: :up}

  def frames(input, opts) do
    part = Keyword.fetch!(opts, :part)
    {columns, rows} = Animation.size!(opts, @min_size)

    if opts[:view] not in [nil, "rays"] do
      raise ArgumentError, "unknown view #{inspect(opts[:view])}, expected: rays"
    end

    {obstacles, organized, guard, width, height} = Day06.parse(input)
    if is_nil(guard), do: raise(ArgumentError, "the map has no guard (^, >, v or <)")

    {start, _direction} = guard

    rays =
      case Day06.walk(organized, guard, width, height) do
        {rays, :out} -> rays
        {_rays, :loop} -> raise ArgumentError, "the guard never leaves this map"
      end

    path = rays |> Enum.flat_map(&cells/1) |> Enum.uniq()

    ctx = %{
      part: part,
      obstacles: obstacles,
      organized: organized,
      guard: guard,
      start: start,
      size: {width, height},
      columns: columns,
      rows: rows,
      path: path,
      patrol: MapSet.new(path),
      title:
        "2024 day 6 part #{part} · guard patrol · #{width} x #{height} map, #{Text.count(MapSet.size(obstacles), "obstacle")}"
    }

    case part do
      1 -> part1(ctx, rays, Day06.part1(input))
      2 -> part2(ctx, Day06.part2(input))
    end
  end

  # =============================================================================================
  # part 1: the patrol, one ray per frame
  # =============================================================================================

  defp part1(ctx, rays, answer) do
    # The frames draw the rays of the solution; they must cover the cells it counts.
    if length(ctx.path) != answer do
      raise "the animated patrol visits #{length(ctx.path)} cells, Day06 counts #{answer}"
    end

    hold = 60_000 |> div(length(rays)) |> max(60) |> min(700)

    steps =
      rays
      |> Enum.scan({[], nil}, fn ray, {walked, _ray} -> {[ray | walked], ray} end)
      |> Enum.with_index()
      |> Enum.map(fn {{walked, ray}, index} ->
        status = [Text.hi("Ray #{index + 1} of #{length(rays)}"), Text.hi(describe(ray, ctx))]
        draw(ctx, status, %{walked: walked, ray: ray}, hold, index == 0)
      end)

    done = [
      Text.hi("She left the map after #{Text.count(length(rays), "ray")}."),
      [Text.hi("Answer: "), Text.green("#{answer} cells visited")]
    ]

    steps ++ [draw(ctx, done, %{walked: rays, guard?: false}, 3000, true)]
  end

  # =============================================================================================
  # part 2: a new obstacle on every cell of the patrol
  # =============================================================================================

  defp part2(ctx, answer) do
    %{organized: organized, guard: guard, size: {width, height}} = ctx
    candidates = ctx.path -- [ctx.start]
    walk = &Day06.walk(organized, guard, width, height, &1)
    verdicts = Enum.map(candidates, &(&1 |> walk.() |> elem(1)))

    if Enum.count(verdicts, &(&1 == :loop)) != answer do
      raise "the animated walks loop #{Enum.count(verdicts, &(&1 == :loop))} times, Day06 counts #{answer}"
    end

    detailed? = length(candidates) <= @detailed
    hold = 60_000 |> div(max(length(candidates), 1)) |> max(20) |> min(400)

    tried =
      candidates
      |> Enum.zip(verdicts)
      |> Stream.with_index(1)
      |> Stream.transform(0, fn {{candidate, verdict}, index}, before ->
        loops = if verdict == :loop, do: before + 1, else: before

        # a loop counts from the frame that shows it
        counts = fn loops ->
          Text.hi("Obstacle #{index} of #{length(candidates)} at #{at(candidate)} · loops found: #{loops} of #{answer}")
        end

        {rays, ^verdict} = walk.(candidate)
        ctx = Map.put(ctx, :extra, candidate)

        frames =
          if detailed? do
            rays
            |> Enum.scan({[], nil}, fn ray, {walked, _ray} -> {[ray | walked], ray} end)
            |> Enum.with_index()
            |> Enum.map(fn {{walked, ray}, i} ->
              last? = i == length(rays) - 1
              loop? = last? and verdict == :loop
              text = if loop?, do: Text.red(loop_text(ray)), else: Text.hi(describe(ray, ctx))
              state = %{walked: walked, ray: ray, loop?: loop?}
              found = if last?, do: loops, else: before
              draw(ctx, [counts.(found), text], state, if(last?, do: 900, else: 130), i == 0)
            end)
          else
            text =
              case verdict do
                :loop -> Text.red("She comes back to a turn she has made before: a loop.")
                :out -> Text.hi("She leaves the map after #{Text.count(length(rays), "ray")}.")
              end

            [
              draw(
                ctx,
                [counts.(loops), text],
                %{walked: rays, loop?: verdict == :loop, guard?: false},
                hold,
                index == 1
              )
            ]
          end

        {frames, loops}
      end)

    loops = for {candidate, :loop} <- Enum.zip(candidates, verdicts), do: candidate

    done = [
      Text.hi("Every cell of the patrol was tried. Marked are the obstacles that trap her."),
      [Text.hi("Answer: "), Text.green("#{answer} obstacles make a loop")]
    ]

    Stream.concat(tried, [draw(ctx, done, %{extras: loops, guard?: false}, 3000, true)])
  end

  # =============================================================================================
  # drawing
  # =============================================================================================

  defp describe({from, to, direction} = ray, ctx) do
    case ahead(ray, ctx) do
      nil -> "#{direction} from #{at(from)}, no obstacle ahead: leaves the map at #{at(to)}."
      obstacle -> "#{direction} from #{at(from)}, obstacle at #{at(obstacle)}: stops at #{at(to)}, turns right."
    end
  end

  # The obstacle that ended a ray, `nil` when the ray ended at the edge of the map.
  defp ahead({_from, {x, y}, direction}, ctx) do
    {dx, dy} = @steps[direction]
    {width, height} = ctx.size
    if (x + dx) in 0..(width - 1) and (y + dy) in 0..(height - 1), do: {x + dx, y + dy}
  end

  defp loop_text({_from, to, direction}) do
    "#{direction} to #{at(to)}: she has turned right here before, so she walks in a loop."
  end

  defp draw(ctx, status, state, hold, mark) do
    Animation.frame(fn -> lines(ctx, status, state) end, hold, mark)
  end

  defp lines(ctx, status, state) do
    state = Map.merge(%{walked: [], ray: nil, loop?: false, extras: [], guard?: true}, state)
    walked = for ray <- state.walked, cell <- cells(ray), into: MapSet.new(), do: cell
    current = if state.ray, do: MapSet.new(cells(state.ray)), else: MapSet.new()
    extras = MapSet.new(if ctx[:extra], do: [ctx.extra | state.extras], else: state.extras)

    # She stands at the end of the ray, turned right already if an obstacle stopped her there.
    {position, facing} =
      case state.ray do
        nil -> ctx.guard
        {_from, to, direction} = ray -> {to, if(ahead(ray, ctx), do: @right[direction], else: direction)}
      end

    cell = fn position_xy ->
      cond do
        state.guard? and position_xy == position -> {@guard, @arrows[facing]}
        MapSet.member?(extras, position_xy) -> @extra
        MapSet.member?(ctx.obstacles, position_xy) -> @obstacle
        position_xy == ctx.start -> @start
        MapSet.member?(current, position_xy) -> {if(state.loop?, do: @loop, else: @ray), " "}
        MapSet.member?(walked, position_xy) -> {if(state.loop?, do: @loop, else: @walked), " "}
        ctx.part == 2 and MapSet.member?(ctx.patrol, position_xy) -> {@patrol, " "}
        true -> {nil, "·"}
      end
    end

    header =
      [
        Text.hi(ctx.title),
        "",
        Text.mid("The guard walks straight until an obstacle is right ahead, then turns right."),
        Text.mid("The solution keeps the obstacles sorted per row and column, finds the next one"),
        Text.mid(explain(ctx.part)),
        ""
      ] ++ status ++ [""]

    # A map too large for the terminal is drawn smaller, but only as far as the current ray
    # needs: a short ray would otherwise disappear behind the guard in a single pixel.
    show = if state.ray, do: around(state.ray, ctx.size)
    room = [columns: ctx.columns, rows: ctx.rows - length(header) - 2, show: show, rank: &rank/1]

    %{zoom: zoom} = Canvas.layout(ctx.size, room)

    legend = [
      "",
      Enum.intersperse(
        [
          Text.legend(@start, "start"),
          Text.legend({@guard, "^"}, "guard"),
          Text.legend(@obstacle, "obstacle"),
          Text.legend({@ray, " "}, "ray"),
          Text.legend({@walked, " "}, "walked")
        ] ++
          if(ctx.part == 2, do: [Text.legend(@extra, "new"), Text.legend({@loop, " "}, "loop")], else: []) ++
          if(zoom == 1, do: [], else: [Text.faint("zoom 1:#{zoom}")]),
        "  "
      )
    ]

    header ++ Canvas.draw(ctx.size, cell, room) ++ legend
  end

  defp explain(1), do: "with a binary search and jumps the whole ray at once. One frame is one ray."
  defp explain(2), do: "with a binary search and jumps. Part 2 tries an obstacle on every patrol cell."

  # When zoomed out, a pixel shows the most telling cell behind it.
  defp rank({@guard, _arrow}), do: 7
  defp rank(@extra), do: 6
  defp rank({@loop, _glyph}), do: 5
  defp rank({@ray, _glyph}), do: 5
  defp rank({@walked, _glyph}), do: 4
  defp rank(@start), do: 3
  defp rank(@obstacle), do: 2
  defp rank({@patrol, _glyph}), do: 1
  defp rank(_cell), do: 0

  # The box of cells around a ray, with some of the map on every side for orientation.
  defp around({{x1, y1}, {x2, y2}, _direction}, {width, height}) do
    margin = 4

    {{max(min(x1, x2) - margin, 0), max(min(y1, y2) - margin, 0)},
     {min(max(x1, x2) + margin, width - 1), min(max(y1, y2) + margin, height - 1)}}
  end

  defp cells({{x1, y1}, {x2, y2}, _direction}) do
    for x <- x1..x2//if(x2 < x1, do: -1, else: 1), y <- y1..y2//if(y2 < y1, do: -1, else: 1), do: {x, y}
  end

  defp at({x, y}), do: "(#{x},#{y})"
end
