defmodule AdventOfCode.Year2026.Day04.Visualization.Conflicts do
  @moduledoc """
  The second solution (`Day04.part2_fft/1`) as frames, in its two steps:

    1. the table of conflicting distances: slide a copy of the barcode along itself and mark every
       distance at which two readable colors differ;
    2. the search: the first length whose multiples `p, 2p, 3p, ...` are all unmarked.

  The FFT itself is not animated. It is only a fast way to fill the table of step 1, so the
  frames compare the pairs one distance at a time and check the result against the table that
  `Day04.conflict_distances/1` computes.
  """

  alias AdventOfCode.Animation
  alias AdventOfCode.Animation.Text
  alias AdventOfCode.Year2026.Day04
  alias AdventOfCode.Year2026.Day04.Visualization.Draw

  @blank %{
    # the distance the copy of the barcode is moved by, with the conflicting pairs found there
    shift: nil,
    pairs: [],
    # how much of the table is filled in, and whether it is the subject of the frame (step 1)
    known: 0,
    filling?: false,
    # multiples of the candidate length found free of conflicts, and the one that is not
    hops: [],
    hit: nil,
    explain: [],
    status: "",
    note: "",
    tried: []
  }

  @step1 [
    "Two positions d apart are printed by the same instruction whenever the length",
    "divides d. Slide a copy of the barcode d to the right and compare the overlap:",
    "two readable colors that differ make d a conflicting distance."
  ]

  @fft "The solution fills this row for all distances at once with three FFTs."

  def frames(ctx) do
    %{barcode: barcode, n: n} = ctx
    conflicts = for d <- 1..(n - 1)//1, into: %{}, do: {d, pairs(barcode, n, d)}

    verify!(barcode, n, conflicts)

    Stream.concat(
      Stream.map(1..(n - 1)//1, &distance(ctx, conflicts, &1)),
      Stream.flat_map(1..ctx.answer, &candidate(ctx, conflicts, &1))
    )
  end

  # The left positions `i` of the pairs `{i, i + d}` holding two different readable colors.
  defp pairs(barcode, n, d) do
    for i <- 0..(n - 1 - d)//1,
        a = :binary.at(barcode, i),
        b = :binary.at(barcode, i + d),
        a != ?? and b != ?? and a != b,
        do: i
  end

  # The frames must show the table the solution works with. The solution answers barcodes of one
  # color without building a table, so there is nothing to compare for them.
  defp verify!(_barcode, n, _conflicts) when n <= 1, do: :ok

  defp verify!(barcode, _n, conflicts) do
    [0 | table] = barcode |> Nx.from_binary(:u8) |> Day04.conflict_distances() |> Nx.to_flat_list()
    drawn = for d <- 1..map_size(conflicts)//1, do: if(conflicts[d] == [], do: 0, else: 1)

    if table != drawn do
      raise "the animated conflict table of #{inspect(barcode)} disagrees with Day04.conflict_distances/1"
    end
  end

  defp distance(ctx, conflicts, d) do
    status =
      case conflicts[d] do
        [] ->
          "distance #{d} · no two readable colors #{d} apart differ"

        [i | _] ->
          [
            Text.hi("distance #{d} · positions #{i} and #{i + d} hold "),
            Draw.tile(1, :binary.at(ctx.barcode, i), true),
            Text.hi(" and "),
            Draw.tile(1, :binary.at(ctx.barcode, i + d), true),
            Text.red(": no length dividing #{d} can work")
          ]
      end

    state = %{
      shift: d,
      pairs: conflicts[d],
      known: d,
      filling?: true,
      explain: @step1,
      status: status,
      note: Text.mid(@fft)
    }

    draw(ctx, conflicts, state, if(conflicts[d] == [], do: 350, else: 900), d == 1)
  end

  defp candidate(ctx, conflicts, p) do
    %{n: n} = ctx
    multiples = Enum.to_list(p..(n - 1)//p)
    hit = Enum.find(multiples, &(conflicts[&1] != []))

    if is_nil(hit) != (p == ctx.answer) do
      raise "the animated search of #{inspect(ctx.barcode)} disagrees with Day04 at #{p} instructions"
    end

    explain = [
      "Try #{Text.count(p, "instruction")}: positions #{p}, #{2 * p}, #{3 * p}, ... apart get the same",
      "instruction, so none of these distances may be a conflicting one.",
      ""
    ]

    base = %{known: n - 1, explain: explain, tried: for(q <- 1..(p - 1)//1, do: {q, :fail})}
    free = Enum.take_while(multiples, &(&1 != hit))

    steps =
      for {m, k} <- Enum.with_index(free, 1) do
        state = Map.merge(base, %{hops: Enum.take(free, k), status: "#{p} × #{k} = #{m} is free of conflicts"})
        draw(ctx, conflicts, state, 220, k == 1)
      end

    steps ++ [draw(ctx, conflicts, Map.merge(base, verdict(ctx, conflicts, p, free, hit)), hold(ctx, hit), free == [])]
  end

  defp hold(ctx, nil), do: ctx.done_hold
  defp hold(_ctx, _hit), do: 1100

  defp verdict(ctx, _conflicts, p, free, nil) do
    status =
      case free do
        [] -> "No two positions are #{p} or more apart: a length of #{p} always works."
        _ -> "No multiple of #{p} is a conflicting distance: a length of #{p} works."
      end

    %{hops: free, status: status, note: ctx.done, tried: tried(p, :ok)}
  end

  defp verdict(_ctx, conflicts, p, free, hit) do
    status = [
      Text.hi("#{p} × #{div(hit, p)} = #{hit} is a conflicting distance"),
      Text.red(": this length cannot work")
    ]

    %{hops: free, hit: hit, shift: hit, pairs: conflicts[hit], status: status, tried: tried(p, :fail)}
  end

  defp tried(p, verdict), do: for(q <- 1..(p - 1)//1, do: {q, :fail}) ++ [{p, verdict}]

  defp draw(ctx, conflicts, state, hold, mark) do
    Animation.frame(fn -> lines(ctx, conflicts, state) end, hold, mark)
  end

  defp lines(ctx, conflicts, state) do
    %{barcode: barcode, n: n, w: w} = ctx
    s = Map.merge(@blank, state)

    # The copy is cut off at the end of the barcode, so a conflicting pair is one column: the
    # right position in the barcode above the left position in the copy.
    columns = Enum.map(s.pairs, &(&1 + (s.shift || 0)))
    lit? = fn column -> columns == [] or column in columns end

    [
      Text.hi(ctx.title),
      "",
      Draw.row("barcode", for(i <- 0..(n - 1), do: Draw.tile(w, :binary.at(barcode, i), lit?.(i)))),
      Draw.row("", Draw.numbers(w, n)),
      copy(ctx, s.shift, lit?),
      Draw.row("", Draw.marks(w, n, columns, Text.red("✗"))),
      ""
    ] ++
      Enum.map(s.explain, &Text.mid/1) ++
      [
        "",
        Text.text(s.status),
        Text.text(s.note),
        "",
        Draw.tried(ctx.columns, s.tried),
        "",
        Draw.row("distance", Draw.numbers(w, n)),
        Draw.row("conflict", for(d <- 0..(n - 1), do: table_cell(w, conflicts, s, d))),
        Draw.row("", for(d <- 0..(n - 1), do: pointer(w, s, d)))
      ]
  end

  defp copy(_ctx, nil, _lit?), do: ""

  defp copy(ctx, shift, lit?) do
    %{barcode: barcode, n: n, w: w} = ctx
    tiles = for i <- 0..(n - 1 - shift)//1, do: Draw.tile(w, :binary.at(barcode, i), lit?.(i + shift))
    Draw.row("copy +#{shift}", [List.duplicate(Draw.blank(w), shift), tiles])
  end

  # Distance 0 compares every position with itself and is never looked at.
  defp table_cell(w, _conflicts, _s, 0), do: Draw.blank(w)
  defp table_cell(w, _conflicts, %{known: known}, d) when d > known, do: Draw.blank(w)

  defp table_cell(w, conflicts, s, d) do
    conflict? = conflicts[d] != []

    cond do
      conflict? and (s.filling? or d == s.hit) -> Draw.mark(w, Text.red("✗"))
      conflict? -> Draw.mark(w, Text.dim_red("✗"))
      d in s.hops -> Draw.mark(w, Text.green("✓"))
      true -> Draw.mark(w, Text.faint("·"))
    end
  end

  defp pointer(w, s, d) do
    cond do
      d == s.hit -> Draw.mark(w, Text.red("▲"))
      d in s.hops or (s.filling? and d == s.shift) -> Draw.mark(w, Text.hi("▲"))
      true -> Draw.blank(w)
    end
  end
end
