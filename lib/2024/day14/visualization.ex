defmodule AdventOfCode.Year2024.Day14.Visualization do
  @moduledoc """
  Terminal animation of the Day 14 robots, played by `mix advent_of_code.visualize`.

  One frame is one second: every robot moved once by `Day14.simulate/2`. Part 1 runs for 100
  seconds and then counts the quarters. Part 2 runs until `Day14.is_interesting?/1` is true and
  shows the two variances it looks at, so the second in which the picture appears is the last
  frame.
  """

  alias AdventOfCode.Animation
  alias AdventOfCode.Animation.Canvas
  alias AdventOfCode.Animation.Text
  alias AdventOfCode.Year2024.Day14

  # a classic 80x24 terminal, where the player keeps two rows for itself
  @min_size {80, 22}

  # The room of the puzzle, and the smaller one of its example.
  @room {101, 103}
  @example {11, 7}

  @one {74, 222, 128}
  @two {160, 235, 120}
  @many {235, 205, 85}
  @middle {74, 34, 32}
  @uncounted {96, 96, 104}

  def frames(input, opts) do
    part = Keyword.fetch!(opts, :part)
    {columns, rows} = Animation.size!(opts, @min_size)

    if opts[:view] not in [nil, "robots"] do
      raise ArgumentError, "unknown view #{inspect(opts[:view])}, expected: robots"
    end

    robots = Day14.parse(input)
    if robots == [], do: raise(ArgumentError, "the input has no robots")

    {example_x, example_y} = @example
    example? = Enum.all?(robots, fn {{x, y}, _v} -> x < example_x and y < example_y end)

    # Part 2 of the solution always works in the full room.
    size = if part == 1 and example?, do: @example, else: @room
    {width, height} = size

    ctx = %{
      part: part,
      size: size,
      columns: columns,
      rows: rows,
      title: "2024 day 14 part #{part} · #{Text.count(length(robots), "robot")} in a #{width} x #{height} room"
    }

    case part do
      1 -> part1(ctx, robots, Day14.part1(input, size))
      2 -> part2(ctx, robots)
    end
  end

  # =============================================================================================
  # part 1: 100 seconds, then the quarters
  # =============================================================================================

  defp part1(ctx, robots, answer) do
    seconds =
      robots
      |> Stream.iterate(&step(&1, ctx.size))
      |> Stream.take(101)
      |> Stream.with_index()
      |> Stream.map(fn {robots, second} ->
        draw(ctx, robots, [Text.hi("second #{second} of 100"), ""], %{}, 150, second == 0)
      end)

    after_100 = fn -> robots |> Stream.iterate(&step(&1, ctx.size)) |> Enum.at(100) end
    Stream.concat(seconds, Stream.map([answer], &quarters(ctx, after_100.(), &1)))
  end

  defp quarters(ctx, robots, answer) do
    {width, height} = ctx.size
    {mid_x, mid_y} = {div(width - 1, 2), div(height - 1, 2)}

    counts =
      for above? <- [true, false], left? <- [true, false] do
        Enum.count(robots, fn {{x, y}, _v} -> x != mid_x and y != mid_y and x < mid_x == left? and y < mid_y == above? end)
      end

    # The frames move the robots with the solution's own step; the quarters must multiply to its answer.
    if Enum.product(counts) != answer do
      raise "the animated quarters hold #{inspect(counts)}, Day14 answers #{answer}"
    end

    status = [
      Text.hi("Robots per quarter (top left, top right, bottom left, bottom right):"),
      [Text.hi("#{Enum.join(counts, " x ")} = "), Text.green("#{answer}"), Text.hi("  (Answer: #{answer})")]
    ]

    draw(ctx, robots, status, %{middle: {mid_x, mid_y}}, 3000, true)
  end

  # =============================================================================================
  # part 2: until the robots huddle
  # =============================================================================================

  defp part2(ctx, robots) do
    {width, height} = ctx.size
    # After width x height seconds every robot is back where it started.
    period = width * height

    found =
      robots
      |> Stream.iterate(&step(&1, ctx.size))
      |> Stream.with_index()
      |> Stream.drop(1)
      |> Stream.take(period)
      |> Enum.find(fn {robots, _second} -> Day14.is_interesting?(robots) end)

    answer =
      case found do
        nil -> raise ArgumentError, "the robots never huddle: no second has both variances below 500"
        {_robots, second} -> second
      end

    if Day14.part2(unparse(robots), false) != answer do
      raise "the animated robots huddle in second #{answer}, Day14 answers otherwise"
    end

    hold = 90_000 |> div(answer) |> max(12) |> min(150)

    robots
    |> Stream.iterate(&step(&1, ctx.size))
    |> Stream.take(answer + 1)
    |> Stream.with_index()
    |> Stream.map(fn {robots, second} ->
      {var_x, var_y} = Day14.variances(robots)
      last? = second == answer

      status = [
        [Text.hi("second #{second} · variance of x "), variance(var_x), Text.hi(" · variance of y "), variance(var_y)],
        if(last?, do: [Text.hi("Both are below 500: the robots huddle. Answer: "), Text.green("#{answer}")], else: "")
      ]

      draw(ctx, robots, status, %{}, if(last?, do: 3000, else: hold), second == 0 or last?)
    end)
  end

  defp variance(value) do
    text = value |> round() |> Integer.to_string() |> String.pad_leading(4)
    if value < 500, do: Text.green(text), else: Text.hi(text)
  end

  # The solution parses its input itself, so the robots go back in as text.
  defp unparse(robots) do
    Enum.map_join(robots, "\n", fn {{x, y}, {vx, vy}} -> "p=#{x},#{y} v=#{vx},#{vy}" end)
  end

  # =============================================================================================
  # drawing
  # =============================================================================================

  defp step(robots, size), do: Enum.map(robots, &Day14.simulate(&1, size))

  defp draw(ctx, robots, status, state, hold, mark) do
    Animation.frame(fn -> lines(ctx, robots, status, state) end, hold, mark)
  end

  defp lines(ctx, robots, status, state) do
    counts = Enum.frequencies_by(robots, &elem(&1, 0))
    {mid_x, mid_y} = Map.get(state, :middle, {nil, nil})

    cell = fn {x, y} = position ->
      middle? = x == mid_x or y == mid_y

      case {counts[position], middle?} do
        {nil, true} -> {@middle, " "}
        {nil, false} -> nil
        {count, true} -> {@uncounted, digit(count)}
        {1, false} -> {@one, "1"}
        {2, false} -> {@two, "2"}
        {count, false} -> {@many, digit(count)}
      end
    end

    header =
      [
        Text.hi(ctx.title),
        "",
        Text.mid("Every robot moves by its velocity once a second and wraps around at the edges.")
      ] ++ explain(ctx.part) ++ [""] ++ status ++ [""]

    room = [columns: ctx.columns, rows: ctx.rows - length(header) - 2]
    %{zoom: zoom} = Canvas.layout(ctx.size, room)

    legend = [
      "",
      Enum.intersperse(
        [
          Text.legend({@one, "1"}, "one robot"),
          Text.legend({@two, "2"}, "two"),
          Text.legend({@many, "3"}, "more")
        ] ++
          if(mid_x, do: [Text.legend({@middle, " "}, "middle, not counted")], else: []) ++
          if(zoom == 1, do: [], else: [Text.faint("zoom 1:#{zoom}")]),
        "  "
      )
    ]

    header ++ Canvas.draw(ctx.size, cell, room) ++ legend
  end

  defp explain(1) do
    [
      Text.mid("After 100 seconds the robots in each quarter are counted and the counts are"),
      Text.mid("multiplied. The middle row and the middle column belong to no quarter.")
    ]
  end

  defp explain(2) do
    [
      Text.mid("At some second the robots form a picture. The solution looks for the second in"),
      Text.mid("which they huddle: the variance of their x and of their y are both below 500.")
    ]
  end

  defp digit(count), do: count |> min(9) |> Integer.to_string()
end
