defmodule AdventOfCode.Year2019.Intcode.State do
  @moduledoc false
  use TypedStruct

  alias AdventOfCode.Year2019.Intcode.Memory

  @type status() :: :ready | :waiting_input | :halted | :errored

  typedstruct do
    field :memory, Memory.memory()
    field :instruction_pointer, integer(), default: 0
    field :relative_base, integer(), default: 0
    field :status, status(), default: :ready
    field :error, term(), default: nil
  end
end
