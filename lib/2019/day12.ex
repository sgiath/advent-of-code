defmodule AdventOfCode.Year2019.Day12 do
  @moduledoc ~S"""
  https://adventofcode.com/2019/day/12
  """
  use AdventOfCode, year: 2019, day: 12

  # =============================================================================================
  # input
  # =============================================================================================

  @impl AdventOfCode
  def test_input do
    """
    <x=-8, y=-10, z=0>
    <x=5, y=5, z=10>
    <x=2, y=-7, z=3>
    <x=9, y=-8, z=-3>
    """
  end

  @line_regex ~r/^<x=(-?\d+), y=(-?\d+), z=(-?\d+)>$/

  def parse(input) do
    input
    |> String.split("\n", trim: true)
    |> Enum.map(&parse_moon/1)
  end

  defp parse_moon(line) do
    [_, x, y, z] = Regex.run(@line_regex, String.trim(line))

    %{
      position: {String.to_integer(x), String.to_integer(y), String.to_integer(z)},
      velocity: {0, 0, 0}
    }
  end

  # =============================================================================================
  # part 1
  # =============================================================================================

  @impl AdventOfCode
  def part1(input) do
    total_energy_after(input, 1000)
  end

  def total_energy_after(input, steps) do
    input
    |> parse()
    |> simulate(steps)
    |> total_energy()
  end

  # =============================================================================================
  # part 2
  # =============================================================================================

  @impl AdventOfCode
  def part2(input) do
    input
    |> parse()
    |> repeat_period()
  end

  # =============================================================================================
  # utils
  # =============================================================================================

  defp simulate(moons, 0), do: moons

  defp simulate(moons, steps) when steps > 0 do
    Enum.reduce(1..steps, moons, fn _step, moons -> step(moons) end)
  end

  defp step(moons) do
    moons
    |> apply_gravity()
    |> apply_velocity()
  end

  defp apply_gravity(moons) do
    Enum.map(moons, fn moon ->
      velocity =
        Enum.reduce(moons, moon.velocity, fn other, velocity ->
          adjust_velocity(moon.position, other.position, velocity)
        end)

      %{moon | velocity: velocity}
    end)
  end

  defp adjust_velocity({x, y, z}, {other_x, other_y, other_z}, {vx, vy, vz}) do
    {
      vx + gravity_delta(x, other_x),
      vy + gravity_delta(y, other_y),
      vz + gravity_delta(z, other_z)
    }
  end

  defp gravity_delta(position, other_position) when position < other_position, do: 1
  defp gravity_delta(position, other_position) when position > other_position, do: -1
  defp gravity_delta(_position, _other_position), do: 0

  defp apply_velocity(moons) do
    Enum.map(moons, fn %{position: position, velocity: velocity} = moon ->
      %{moon | position: add(position, velocity)}
    end)
  end

  defp add({x, y, z}, {vx, vy, vz}), do: {x + vx, y + vy, z + vz}

  defp total_energy(moons) do
    moons
    |> Enum.map(&moon_energy/1)
    |> Enum.sum()
  end

  defp moon_energy(%{position: position, velocity: velocity}) do
    axis_energy(position) * axis_energy(velocity)
  end

  defp axis_energy({x, y, z}) do
    abs(x) + abs(y) + abs(z)
  end

  defp repeat_period(moons) do
    # Each axis evolves independently; the full state repeats when all axis cycles align.
    0..2
    |> Enum.map(fn axis ->
      moons
      |> axis_state(axis)
      |> axis_period()
    end)
    |> Enum.reduce(1, &lcm/2)
  end

  defp axis_state(moons, axis) do
    Enum.map(moons, fn %{position: position, velocity: velocity} ->
      {elem(position, axis), elem(velocity, axis)}
    end)
  end

  defp axis_period(initial_state) do
    initial_state
    |> step_axis()
    |> axis_period(initial_state, 1)
  end

  defp axis_period(state, initial_state, steps) when state == initial_state, do: steps

  defp axis_period(state, initial_state, steps) do
    state
    |> step_axis()
    |> axis_period(initial_state, steps + 1)
  end

  defp step_axis(moons) do
    Enum.map(moons, fn {position, velocity} ->
      velocity =
        Enum.reduce(moons, velocity, fn {other_position, _other_velocity}, velocity ->
          velocity + gravity_delta(position, other_position)
        end)

      {position + velocity, velocity}
    end)
  end

  defp lcm(a, b), do: div(a * b, Integer.gcd(a, b))
end
