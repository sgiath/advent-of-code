defmodule AdventOfCode.Year2026.Day04.Visualization.Scan do
  @moduledoc """
  The residue scan (`Day04.min_period/1`) as frames.

  For every candidate length `p` the barcode is wrapped into rows of `p`, which puts each residue
  class into one column. A pointer then reads the columns in the order of `Day04.valid_period?/3`:
  column by column, top to bottom, stopping at the first two readable colors that differ.

  A long barcode (`ctx.long?`) has too many lengths and positions for a frame per read. Its
  rejected lengths are one frame each, the conflict that rejects them, and the length that works
  is one frame per column. It does not fit in one row, and wrapped it can be wider than the
  terminal as well, so it is only shown wrapped, cut to the columns around the one being read.
  """

  alias AdventOfCode.Animation
  alias AdventOfCode.Animation.Text
  alias AdventOfCode.Year2026.Day04
  alias AdventOfCode.Year2026.Day04.Visualization.Draw

  @blank %{
    lit: :all,
    # positions pointed at in the barcode; the last one is also pointed at in the wrapped barcode
    pointers: [],
    # the column pointed at when no single position is
    column: nil,
    slots: %{},
    printed?: false,
    verdict: nil,
    status: "",
    note: ""
  }

  def frames(ctx), do: Stream.flat_map(1..ctx.answer, &candidate(ctx, &1))

  defp candidate(ctx, p) do
    %{barcode: barcode, n: n} = ctx
    {reads, verdict} = walk(barcode, n, p, 0, [])

    # The animation walks the barcode on its own to have something to draw; it must reach the
    # verdict of the real solution for every length it shows.
    if verdict == :ok != Day04.valid_period?(barcode, n, p) or verdict == :ok != (p == ctx.answer) do
      raise "the animated scan of #{inspect(barcode, printable_limit: 40)} disagrees with Day04 at #{p} instructions"
    end

    # The color every fully read column ended up with (the last read of a slot wins).
    settled = Map.new(reads, &{&1.slot, &1.color || ?*})

    if ctx.long?, do: outline(ctx, p, reads, verdict, settled), else: steps(ctx, p, reads, verdict, settled)
  end

  defp steps(ctx, p, reads, verdict, settled) do
    frames = Enum.map(reads, &draw(ctx, p, read_state(ctx.n, p, settled, &1), hold(&1)))
    [intro(ctx, p) | frames] ++ if(verdict == :ok, do: success(ctx, p, settled), else: [])
  end

  # The frames of a long barcode: the conflict that rejects a length, or every column of the
  # length that works. Only the first length and the one that works start a section, so the
  # player can jump over the rejected ones.
  defp outline(ctx, p, reads, :conflict, settled) do
    [draw(ctx, p, read_state(ctx.n, p, settled, List.last(reads)), outline_hold(ctx, 400), p == 1)]
  end

  defp outline(ctx, p, _reads, :ok, settled) do
    hold = outline_hold(ctx, 200)
    # lazy: a frame of a long barcode is big and the working length can have thousands of columns
    columns = Stream.map(0..(p - 1), &draw(ctx, p, column_state(ctx.n, p, settled, &1), hold))
    Stream.concat([[intro(ctx, p)], columns, success(ctx, p, settled)])
  end

  # The rejected lengths together and the columns of the working one each take about a minute at
  # normal speed, but no frame is shorter than a terminal can draw or longer than `longest`.
  defp outline_hold(ctx, longest), do: 60_000 |> div(ctx.answer) |> max(20) |> min(longest)

  defp intro(ctx, p) do
    wrapped = "#{Text.count(ctx.n, "position")} wrap into #{Text.count(div(ctx.n + p - 1, p), "row")} of #{p}"
    draw(ctx, p, %{status: "#{wrapped}. Reading the columns left to right."}, 900, true)
  end

  # Same order as `Day04.valid_period?/3`, but every position read is recorded together with what
  # the column is known to hold after it.
  defp walk(_barcode, _n, p, slot, reads) when slot == p, do: {Enum.reverse(reads), :ok}

  defp walk(barcode, n, p, slot, reads) do
    case walk_slot(barcode, n, p, slot, slot, nil, reads) do
      {:ok, reads} -> walk(barcode, n, p, slot + 1, reads)
      {:conflict, reads} -> {Enum.reverse(reads), :conflict}
    end
  end

  defp walk_slot(_barcode, n, _p, _slot, i, _first, reads) when i >= n, do: {:ok, reads}

  # `first` is the position of the first readable color in this column, `nil` before there is one.
  defp walk_slot(barcode, n, p, slot, i, first, reads) do
    char = :binary.at(barcode, i)
    color = first && :binary.at(barcode, first)
    read = %{slot: slot, at: i, char: char, first: first, color: color, outcome: :unreadable}

    cond do
      char == ?? ->
        walk_slot(barcode, n, p, slot, i + p, first, [read | reads])

      is_nil(first) ->
        walk_slot(barcode, n, p, slot, i + p, i, [%{read | first: i, color: char, outcome: :first} | reads])

      char == color ->
        walk_slot(barcode, n, p, slot, i + p, first, [%{read | outcome: :agree} | reads])

      true ->
        {:conflict, [%{read | outcome: :conflict} | reads]}
    end
  end

  defp hold(%{outcome: :unreadable}), do: 160
  defp hold(%{outcome: :conflict}), do: 1600
  defp hold(_read), do: 260

  defp read_state(_n, _p, settled, %{outcome: :conflict} = read) do
    %{
      lit: MapSet.new([read.first, read.at]),
      pointers: [read.first, read.at],
      slots: settled |> earlier(read.slot) |> Map.put(read.slot, :conflict),
      verdict: :fail,
      status: status(read)
    }
  end

  defp read_state(n, p, settled, read) do
    %{
      lit: MapSet.new(read.slot..(n - 1)//p),
      pointers: [read.at],
      slots: settled |> earlier(read.slot) |> Map.put(read.slot, read.color || :pending),
      status: status(read)
    }
  end

  # A whole column at once: what all its reads together found.
  defp column_state(n, p, settled, slot) do
    positions = slot..(n - 1)//p
    read = "slot #{slot} · #{Text.count(Range.size(positions), "position")}"

    status =
      case settled[slot] do
        ?* -> "#{read}, none of them readable: any color fits"
        color -> [Text.hi("#{read}, every readable one is "), Draw.tile(1, color, true)]
      end

    %{lit: MapSet.new(positions), column: slot, slots: earlier(settled, slot + 1), status: status}
  end

  defp earlier(settled, slot), do: Map.filter(settled, fn {s, _color} -> s < slot end)

  defp status(%{outcome: :unreadable} = read) do
    "slot #{read.slot} · position #{read.at} is unreadable, any color fits there"
  end

  defp status(%{outcome: :first} = read) do
    [
      Text.hi("slot #{read.slot} · position #{read.at} is "),
      Draw.tile(1, read.char, true),
      Text.hi(", so instruction #{read.slot} has to print "),
      Draw.tile(1, read.char, true)
    ]
  end

  defp status(%{outcome: :agree} = read) do
    [
      Text.hi("slot #{read.slot} · position #{read.at} is "),
      Draw.tile(1, read.char, true),
      Text.hi(" again, same as position #{read.first}")
    ]
  end

  defp status(%{outcome: :conflict} = read) do
    [
      Text.hi("slot #{read.slot} · position #{read.at} is "),
      Draw.tile(1, read.char, true),
      Text.hi(" but position #{read.first} is "),
      Draw.tile(1, read.color, true),
      Text.red(": this length cannot work")
    ]
  end

  defp success(ctx, p, settled) do
    agree = "No column holds two different colors: this barcode needs #{Text.count(p, "instruction")}."
    repeat = "Repeating them gives the `printed` row; * can be any color."
    done = %{slots: settled, verdict: :ok}

    if ctx.long? do
      [draw(ctx, p, Map.merge(done, %{status: agree, note: ctx.done}), ctx.done_hold)]
    else
      [
        draw(ctx, p, Map.put(done, :status, agree), 1200),
        draw(ctx, p, Map.merge(done, %{printed?: true, status: repeat, note: ctx.done}), ctx.done_hold)
      ]
    end
  end

  defp draw(ctx, p, state, hold, mark \\ false) do
    Animation.frame(fn -> lines(ctx, p, state) end, hold, mark)
  end

  defp lines(ctx, p, state) do
    %{w: w} = ctx
    s = Map.merge(@blank, state)
    lit? = fn i -> s.lit == :all or MapSet.member?(s.lit, i) end
    focus = List.last(s.pointers)
    column = s.column || (focus && rem(focus, p))
    pointer = if s.verdict == :fail, do: &Text.red/1, else: &Text.hi/1

    # The columns of the wrapped barcode that fit in the terminal, centered on the pointer.
    shown = min(p, ctx.cells)
    first = ((column || 0) - div(shown, 2)) |> max(0) |> min(p - shown)
    slots = first..(first + shown - 1)

    window =
      if shown < p, do: Draw.row("", Text.mid("slots #{first} to #{first + shown - 1} of #{p}")), else: ""

    header =
      [Text.hi(ctx.title), ""] ++
        barcode(ctx, p, s, lit?, pointer) ++
        [
          Text.mid("Try #{Text.count(p, "instruction")}: the printer repeats them, so position i gets"),
          Text.mid("instruction i mod #{p}. Wrapping the barcode every #{Text.count(p, "position")} puts the"),
          Text.mid("output of each instruction in one column, whose readable colors must all agree."),
          "",
          Text.text(s.status),
          Text.text(s.note),
          "",
          Draw.tried(ctx.columns, tried(p, s.verdict)),
          window,
          Draw.row("slot", Draw.numbers(w, first, shown)),
          Draw.row("prints", for(slot <- slots, do: slot_cell(w, s.slots[slot]))),
          Draw.row("", Draw.marks(w, shown, if(column, do: [column - first], else: []), pointer.("▼")))
        ]

    header ++ grid(ctx, p, lit?, focus, slots, ctx.rows - length(header))
  end

  # The barcode in one row with what is printed over it. A long barcode has no such row; it is
  # only shown wrapped.
  defp barcode(%{long?: true}, _p, _s, _lit?, _pointer), do: []

  defp barcode(ctx, p, s, lit?, pointer) do
    %{barcode: barcode, n: n, w: w} = ctx

    printed =
      if s.printed? do
        Draw.row("printed", for(i <- 0..(n - 1), do: Draw.tile(w, s.slots[rem(i, p)], true)))
      else
        ""
      end

    [
      Draw.row("barcode", for(i <- 0..(n - 1), do: Draw.tile(w, :binary.at(barcode, i), lit?.(i)))),
      Draw.row("", Draw.numbers(w, n)),
      Draw.row("", Draw.marks(w, n, s.pointers, pointer.("▲"))),
      printed,
      ""
    ]
  end

  # The barcode wrapped into rows of `p`, cut to the columns in `slots`. A grid taller than the
  # `room` left in the terminal shows a window of rows that follows the pointer.
  defp grid(ctx, p, lit?, focus, slots, room) do
    %{barcode: barcode, n: n, w: w} = ctx
    total = div(n + p - 1, p)
    focus_row = if focus, do: div(focus, p), else: 0

    row = fn j ->
      label = if focus && j == focus_row, do: String.pad_leading("▶", 9), else: ""
      cells = for slot <- slots, i = j * p + slot, i < n, do: Draw.tile(w, :binary.at(barcode, i), lit?.(i))
      Draw.row(label, cells)
    end

    if total <= room do
      Enum.map(0..(total - 1), row)
    else
      visible = room - 2
      first = (focus_row - visible + 1) |> max(0) |> min(total - visible)

      [more(first, "above")] ++
        Enum.map(first..(first + visible - 1), row) ++ [more(total - first - visible, "below")]
    end
  end

  defp more(0, _where), do: ""
  defp more(rows, where), do: Draw.row("", Text.mid("⋮ #{Text.count(rows, "more row")} #{where}"))

  defp slot_cell(w, nil), do: Draw.blank(w)
  defp slot_cell(w, :pending), do: Draw.mark(w, Text.mid("·"))
  defp slot_cell(w, :conflict), do: Draw.mark(w, Text.red("✗"))
  defp slot_cell(w, color), do: Draw.tile(w, color, true)

  defp tried(p, nil), do: for(q <- 1..(p - 1)//1, do: {q, :fail})
  defp tried(p, verdict), do: tried(p, nil) ++ [{p, verdict}]
end
