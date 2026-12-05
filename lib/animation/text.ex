defmodule AdventOfCode.Animation.Text do
  @moduledoc """
  Text styles for the lines of a frame, in the colors the animations share. Everything returns
  chardata whose only escape sequences are SGR colors.
  """

  @reset "\e[0m"

  def hi(text), do: color({230, 230, 233}, text)
  def mid(text), do: color({157, 157, 166}, text)
  def faint(text), do: color({84, 84, 92}, text)
  def red(text), do: color({240, 96, 84}, text)
  def dim_red(text), do: color({120, 52, 46}, text)
  def green(text), do: color({74, 222, 128}, text)

  @doc "`text` in the 24-bit color `rgb`."
  def color({r, g, b}, text), do: ["\e[38;2;#{r};#{g};#{b}m", text, @reset]

  @doc "A status line: plain strings get the default text color, styled chardata is kept as it is."
  def text(text) when is_binary(text), do: hi(text)
  def text(text), do: text

  @doc "A legend entry: a sample of a canvas cell followed by what it stands for."
  def legend(cell, label), do: [AdventOfCode.Animation.Canvas.sample(cell), " ", mid(label)]

  def count(1, noun), do: "1 #{noun}"
  def count(number, noun), do: "#{number} #{noun}s"
end
