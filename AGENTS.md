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

## Performance Expectations

Later puzzles (especially Part 2) may require optimized code.
To inspect hotspots, you can run:

```sh
mix advent_of_code.profile --year 2025 --day 03 --part2
```

Use the results to refine algorithms and data structures, not just micro-optimize.
