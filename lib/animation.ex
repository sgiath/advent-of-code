defmodule AdventOfCode.Animation do
  @moduledoc """
  Plays a stream of `t:AdventOfCode.frame/0` in the terminal.

  On a terminal every frame is drawn over the previous one and the keyboard controls the
  playback; when it ends the last frame is erased and the prompt returns to where the animation
  started. The frames are drawn on the normal screen with the cursor left visible, so there is
  nothing to restore when the VM is stopped from its Ctrl-C break menu. When standard output is
  not a terminal the frames are printed one after another.
  """

  # The stream is consumed lazily, so only this many shown frames are kept for stepping back.
  # A frame that fills a large terminal with colored cells takes tens of kilobytes.
  @history 500

  @speeds [0.25, 0.5, 1.0, 2.0, 4.0, 8.0, 16.0]

  @help "space pause · ←→ step · n next · r restart · -+ speed · q quit"

  # Terminal rows the player keeps for its own status line and the blank line above it.
  @reserved_rows 2

  # How often a frame that stays up checks whether the terminal was resized, in milliseconds.
  @resize_poll 200

  # The size frames are laid out for when standard output is not a terminal.
  @page {120, 60}

  @doc """
  A `t:AdventOfCode.frame/0`: `lines` stay up for `hold` milliseconds; `mark` starts a section.

  Pass the lines as a function when drawing them takes time: it is only called for a frame that
  is shown, which keeps jumping to a section or back to a position after a resize fast.
  """
  def frame(lines, hold, mark \\ false) when is_list(lines) or is_function(lines, 0) do
    %{lines: lines, hold: hold, mark: mark}
  end

  @doc "The lines of a frame, drawn now if the frame holds a function."
  def lines(%{lines: lines}) when is_function(lines, 0), do: lines.()
  def lines(%{lines: lines}), do: lines

  @doc "The lines of a frame as they read on screen, without their colors."
  def text(frame) do
    Enum.map(lines(frame), &(&1 |> IO.chardata_to_string() |> String.replace(~r/\e\[[0-9;]*m/, "")))
  end

  @doc "Whether a frame fits in a terminal of `{columns, rows}`."
  def fits?(frame, {columns, rows}) do
    lines = text(frame)
    length(lines) <= rows and Enum.all?(lines, &(String.length(&1) <= columns))
  end

  @doc """
  The `{columns, rows}` in `opts` that the frames of a day have to fit in. Raises the
  `ArgumentError` of `c:AdventOfCode.visualize/2` when they are less than the day needs.
  """
  def size!(opts, {min_columns, min_rows}) do
    columns = Keyword.get(opts, :columns, 100)
    rows = Keyword.get(opts, :rows, 40)

    if columns < min_columns or rows < min_rows do
      raise ArgumentError,
            "the animation needs #{min_columns} columns and #{min_rows} rows for its frames, got #{columns} and #{rows}"
    end

    {columns, rows}
  end

  @doc """
  Plays the frames returned by `build`.

  `build` receives the `{columns, rows}` the frames have to fit in and returns them as an
  enumerable. It is called again whenever the terminal is resized, and the playback continues
  from the same frame number in the new layout.

  ## Options

    * `:speed` - one of #{Enum.map_join(@speeds, ", ", &to_string/1)}; divides every frame's hold time (default `1.0`)
    * `:paused` - start paused on the first frame and advance with the keyboard (default `false`)
  """
  def play(build, opts \\ []) when is_function(build, 1) do
    speed = Keyword.get(opts, :speed, 1.0)

    if speed not in @speeds do
      raise ArgumentError, "unsupported speed #{inspect(speed)}, expected one of: #{Enum.join(@speeds, ", ")}"
    end

    case terminal_size() do
      nil -> Enum.each(build.(@page), &IO.puts([Enum.intersperse(lines(&1), "\n"), "\n"]))
      size -> interactive(build, size, speed, Keyword.get(opts, :paused, false))
    end
  end

  defp terminal_size do
    with {:ok, columns} <- :io.columns(), {:ok, rows} <- :io.rows() do
      {columns, rows}
    else
      _error -> nil
    end
  end

  defp interactive(build, size, speed, paused?) do
    state = %{
      build: build,
      # the terminal size the frames are laid out for
      size: size,
      # the suspended rest of the stream, `nil` once it has ended
      source: nil,
      # the frame on screen and its number from the start of the stream
      frame: nil,
      index: 0,
      past: [],
      future: [],
      speed: speed,
      paused?: false,
      keys?: false,
      ended?: false,
      # lines of the terminal the player has drawn on
      drawn: 0
    }

    case load(state, 0) do
      :empty ->
        :ok

      state ->
        keys? = start_keys()

        try do
          state = loop(%{state | keys?: keys?, paused?: paused? and keys?})
          close(state.source)
          erase(state)
        catch
          kind, reason ->
            # The error is reported below what is on screen, starting on a line of its own.
            IO.write("\r\n")
            :erlang.raise(kind, reason, __STACKTRACE__)
        end

        :ok
    end
  end

  # Raw mode delivers every key press without waiting for Enter (OTP 28+, `shell:start_interactive/1`).
  # Without it, for example when another shell already owns the terminal, the animation plays through.
  defp start_keys do
    case :shell.start_interactive({:noshell, :raw}) do
      :ok ->
        player = self()
        spawn_link(fn -> read_keys(player) end)
        true

      {:error, _reason} ->
        false
    end
  end

  defp read_keys(player) do
    case IO.getn("", 1) do
      # arrow keys arrive as the escape sequence `ESC [ C` / `ESC [ D`
      "\e" ->
        if IO.getn("", 1) == "[", do: send(player, {:key, "\e[" <> IO.getn("", 1)})
        read_keys(player)

      key when is_binary(key) ->
        send(player, {:key, key})
        read_keys(player)

      _eof_or_error ->
        send(player, :keys_closed)
    end
  end

  defp loop(state) do
    state = state |> fit() |> then(&draw(&1, lines(&1.frame) ++ ["", footer(&1)]))
    hold = if state.paused? or state.ended?, do: :infinity, else: round(state.frame.hold / state.speed)
    wait(state, hold)
  end

  # Waits for a key or the end of the frame's hold time. OTP does not report a resize of the
  # terminal to a `-noshell` VM, so the wait wakes up regularly and draws the frame again for
  # the new size; that restarts its hold time.
  defp wait(state, hold) do
    receive do
      {:key, key} -> key(state, key)
      # standard input ended (it was a pipe or a file): play on without a keyboard
      :keys_closed -> advance(%{state | keys?: false, paused?: false})
    after
      if(hold == :infinity, do: @resize_poll, else: min(hold, @resize_poll)) ->
        cond do
          terminal_size() not in [nil, state.size] -> loop(state)
          hold == :infinity -> wait(state, hold)
          hold > @resize_poll -> wait(state, hold - @resize_poll)
          true -> advance(state)
        end
    end
  end

  defp key(state, key) when key in ["q", "Q"], do: state
  defp key(state, " "), do: loop(%{state | paused?: not state.paused?, ended?: false})
  defp key(state, key) when key in ["\e[C", "l"], do: advance(%{state | paused?: true})
  defp key(state, key) when key in ["\e[D", "h"], do: loop(back(%{state | paused?: true}))
  defp key(state, "n"), do: loop(skip(state))
  defp key(state, "r"), do: loop(restart(state))
  defp key(state, key) when key in ["+", "="], do: loop(%{state | speed: faster(state.speed)})
  defp key(state, "-"), do: loop(%{state | speed: slower(state.speed)})
  defp key(state, _other), do: loop(state)

  # Without a keyboard nobody can leave the last frame, so the animation ends there.
  defp advance(state) do
    case next(state) do
      {:ok, state} -> loop(state)
      {:done, %{keys?: true} = state} -> loop(%{state | ended?: true})
      {:done, state} -> state
    end
  end

  defp next(%{future: [frame | future]} = state), do: {:ok, shown(state, frame, future)}
  defp next(%{source: nil} = state), do: {:done, state}

  defp next(state) do
    case pull(state.source) do
      {frame, source} -> {:ok, shown(%{state | source: source}, frame, [])}
      :empty -> {:done, %{state | source: nil}}
    end
  end

  defp shown(state, frame, future) do
    past = Enum.take([state.frame | state.past], @history)
    %{state | frame: frame, index: state.index + 1, future: future, past: past, ended?: false}
  end

  defp back(%{past: [frame | past]} = state) do
    %{state | frame: frame, index: state.index - 1, past: past, future: [state.frame | state.future], ended?: false}
  end

  defp back(%{past: []} = state), do: state

  # Moves to the first frame of the next section.
  defp skip(state) do
    case next(state) do
      {:ok, %{frame: %{mark: true}} = state} -> state
      {:ok, state} -> skip(state)
      {:done, state} -> %{state | ended?: true}
    end
  end

  defp restart(state), do: reload(%{state | ended?: false}, 0)

  defp faster(speed), do: Enum.find(@speeds, List.last(@speeds), &(&1 > speed))
  defp slower(speed), do: @speeds |> Enum.reverse() |> Enum.find(hd(@speeds), &(&1 < speed))

  # Frames are laid out for one terminal size. After a resize the terminal has rewrapped what was
  # drawn, so the screen is cleared and the stream is built again for the new size.
  defp fit(state) do
    case terminal_size() do
      size when size in [nil, state.size] ->
        state

      size ->
        IO.write("\e[2J\e[H")
        reload(%{state | size: size, drawn: 0}, state.index)
    end
  end

  defp reload(state, index) do
    close(state.source)

    case load(state, index) do
      :empty -> raise "the animation has no frames for a #{inspect(state.size)} terminal"
      loaded -> %{loaded | ended?: state.ended? and loaded.index == state.index}
    end
  end

  # Builds the stream for the current size and moves to frame `index`, or to the last frame of a
  # stream that ends before it. The stream is driven one frame at a time through a suspended reduce.
  defp load(state, index) do
    {columns, rows} = state.size
    frames = state.build.({columns, rows - @reserved_rows})
    source = &Enumerable.reduce(frames, &1, fn frame, _acc -> {:suspend, {:frame, frame}} end)

    case pull(source) do
      {frame, source} -> seek(%{state | frame: frame, index: 0, source: source, past: [], future: []}, index)
      :empty -> :empty
    end
  end

  defp seek(%{index: index} = state, index), do: state

  defp seek(state, index) do
    case next(state) do
      {:ok, state} -> seek(state, index)
      {:done, state} -> state
    end
  end

  # The next frame with the rest of the stream, which is `nil` after the last frame. A stream
  # that halts itself, like `Stream.take/2`, hands its last element over together with its end,
  # so the end of the stream can carry a frame too.
  defp pull(source) do
    case source.({:cont, :none}) do
      {:suspended, {:frame, frame}, source} -> {frame, source}
      {_done_or_halted, {:frame, frame}} -> {frame, nil}
      {_done_or_halted, :none} -> :empty
    end
  end

  # Lets a stream that was not played to its end release what it holds.
  defp close(nil), do: :ok
  defp close(source), do: source.({:halt, nil})

  # Draws `lines` over the lines drawn before: the cursor, which rests at the end of the last
  # drawn line, goes back up to the first one, every line is erased before it is written and the
  # final sequence erases what is left below. Raw mode needs the explicit carriage returns.
  defp draw(state, lines) do
    up = if state.drawn > 1, do: "\e[#{state.drawn - 1}A", else: ""
    IO.write(["\r", up, Enum.map_intersperse(lines, "\r\n", &["\e[2K", &1]), "\e[J"])
    %{state | drawn: length(lines)}
  end

  # Erases the drawn lines one by one and leaves the cursor on the first. Erasing everything
  # below the cursor in one sequence would be shorter, but from the top row tmux (3.8) saves the
  # erased screen in its scrollback.
  defp erase(%{drawn: 0}), do: :ok

  defp erase(state) do
    up = if state.drawn > 1, do: "\e[#{state.drawn - 1}A", else: ""
    IO.write(["\r", up, "\e[2K" |> List.duplicate(state.drawn) |> Enum.intersperse("\e[B"), up])
  end

  defp footer(%{keys?: false} = state), do: status_line(state, "no keyboard control · press Ctrl-C twice to stop")

  defp footer(state) do
    status =
      cond do
        state.ended? -> "end"
        state.paused? -> "paused"
        true -> "playing"
      end

    status_line(state, "#{status} #{speed(state.speed)}× · #{@help}")
  end

  # A line that wrapped would take two rows and break the cursor movement of `draw/2`.
  defp status_line(state, text), do: gray(String.slice(text, 0, elem(state.size, 0)))

  defp speed(speed) when speed == trunc(speed), do: Integer.to_string(trunc(speed))
  defp speed(speed), do: Float.to_string(speed)

  defp gray(text), do: ["\e[38;2;120;120;130m", text, "\e[0m"]
end
