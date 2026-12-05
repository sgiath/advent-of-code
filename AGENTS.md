# Advent of Code

## Core Requirements

- Every solution **must pass its tests**. Treat failing tests as invalid output.
- Prefer **clean, logically clear code** with comments describing the reasoning. Only sacrifice clarity when performance demands it.

## Input Data

You will usually find the example input embedded in the solution file for the day.

The real puzzle input is available here: `priv/<year>/day<day>.in`

Always make sure your code handles both example and real inputs.

## Running the solution

```bash
# only part1 with test inputs
mix advent_of_code --year 2025 --day 03 --part1 --test

# both parts with real input
mix advent_of_code --year 2025 --day 03 --part1 --part2

# run tests for a single day
mix test test/2025/day03_test.exs

# run all soulutions against the known outputs
mix test
```

## Visualizing a solution

A day can implement the optional `visualize/2` callback of `AdventOfCode`: it returns a lazy
stream of frames that `AdventOfCode.Animation` plays in the terminal. Days that have one: 2022
day 14, 2024 day 6, 2024 day 14, 2026 day 3 and 2026 day 4. The code lives next to the solution
in `lib/<year>/dayXX/visualization.ex`.

```bash
# the example of a part; --view picks another view where a day has several
mix advent_of_code.visualize --year 2024 --day 06 --part2 --test

# the real input
mix advent_of_code.visualize --year 2022 --day 14 --part2

# your own input, stepping frame by frame
mix advent_of_code.visualize --year 2026 --day 04 --part1 --input 'o??v???y' --paused
```

- Frames show what the solution does, not a second implementation of the puzzle. Where the
  solution had no step to show, it was changed to expose one (`Day14.step/3` in 2022,
  `Day06.walk/5` in 2024) and now runs on it itself. Every animation compares what it drew with
  the answer of the solution and raises when they differ; keep that check in a new one.
- `AdventOfCode.Animation.Canvas` draws a grid of colored cells and picks the largest of three
  sizes that fits the terminal; `AdventOfCode.Animation.Text` has the shared text colors.
- Which frames an input gets must depend on the input alone, never on `:columns` or `:rows`: the
  player lays the frames out again after a resize and continues from the same frame number. Large
  inputs get fewer frames (one per ray, batch or found square), decided by a count of the input.
- Explanation and status lines have to fit 80 columns; reject what cannot be drawn with an
  `ArgumentError`, which the mix task prints.
- Without a terminal (piped output, an agent's shell) the task prints every frame one after
  another, which is enough to read the layout. The keyboard and in-place drawing need a real
  terminal, for example `tmux` driven with `send-keys` and `capture-pane`.

## Performance Expectations

Later puzzles (especially Part 2) may require optimized code.
To inspect hotspots, you can run:

```sh
mix advent_of_code.profile --year 2025 --day 03 --part2
```

Use the results to refine algorithms and data structures, not just micro-optimize.

## Proofs with Lynx

Some solutions carry [Lynx](https://github.com/josevalim/lynx) laws in their test files (`use Lynx.Case`):
properties stated in Elixir and proven in Lean. They are excluded from `mix test` by default
(`test/test_helper.exs`). Run `mix help Lynx` for the full guide.

```bash
# only the law groups
mix test --only laws

# all tests including law groups
mix test --include laws

# write the translated Lean (and compiled .olean files) to tmp/<test module>/<group>/
LYNX_DEBUG=olean LYNX_CACHE=0 mix test test/2026/day01_laws_test.exs --only laws
```

- The devenv shell provides `elan`; `lean-toolchain` must match the Lean version of the installed Lynx
  (`deps/lynx/lean-toolchain`), so bump both together.
- Lynx translates every module a law reaches, including the Elixir standard library. `cutoff` the branches the
  law never takes (Regex patterns, the `Enumerable` protocol, ranges) when they hit unsupported BIFs or
  unprovable termination.
- Proofs can only use the public lemmas of Lynx's runtime model (`deps/lynx/Lean/Lynx/Modules`); preludes cannot
  `import all` its private definitions. Check what is published before choosing how a solution calls a BIF.
- Keep laws in their own test file (`test/<year>/dayXX_laws_test.exs`), separate from the example tests. Longer
  proofs live as Lean modules in a postlude next to it (`test/2026/day01_postlude/`), and the `~LEAN` proofs
  call into them.
- A function value that itself calls function values consumes one level of the law's depth, so the
  function-table equations of `Erlang.program` are stated at `depth + 1`. State lemmas about such pipelines at
  `depth + k` and pick the law's bound accordingly.
- To iterate on a proof without rerunning Mix, splice it into the generated `laws.lean` (or take a postlude
  module) and elaborate it against the `LYNX_DEBUG=olean` output:
  `LEAN_PATH=<tmp dir>:$PWD/deps/lynx/Lean/.lake/build/lib/lean lake --dir deps/lynx/Lean env lean <file>`.
  Postlude modules need `--root=<postlude dir> -o <tmp dir>/<Module>.olean` so later modules can import them.
- Proofs follow the compiled code, so an Elixir, OTP or Lynx upgrade can break them without a behavior change.
