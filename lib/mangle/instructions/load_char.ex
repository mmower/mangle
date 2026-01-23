defmodule Mangle.Instructions.LoadChar do
  @moduledoc """
  Implements the `load_char` instruction to load a character code into an
  index register.

  # Syntax
    load_char i0, w, 3
    load_char i1, s0, 0

  # Operation
  If the specified index is out of range set the VM error otherwise sets
  the specified register to the character value from the specified string
  register at the specified index.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :load_char

  @impl true
  def execute(%State{} = state, [target, source, index_spec]) do
    {str, state} = State.get_register(state, source)
    {index, state} = State.resolve_value(state, index_spec)

    if index >= 0 && index < length(str) do
      char = Enum.at(str, index)
      State.put_register(state, target, char)
    else
      State.set_error(state, "Invalid index")
    end
  end
end
