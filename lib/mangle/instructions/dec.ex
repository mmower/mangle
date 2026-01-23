defmodule Mangle.Instructions.Dec do
  @moduledoc """
  Implements the `dec` instruction to decrement an index register by 1.

  # Syntax
    dec i0

  # Operation
  Gets the value of the specified index register, decrements it, and
  reassigns to the register.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  import Mangle.Guards

  @impl true
  def opcode, do: :dec

  @impl true
  def execute(%State{} = state, [register]) when is_index_register(register) do
    {current, state} = State.get_register(state, register)
    State.put_register(state, register, current - 1)
  end
end
