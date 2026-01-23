defmodule Mangle.Instructions.Inc do
  @moduledoc """
  Implements the `inc` instruction to increment an index register by 1.

  # Syntax
    inc i0

  # Operation
  Gets the value of the specified index register, increments it, and
  reassigns to the register.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  import Mangle.Guards

  @impl true
  def opcode, do: :inc

  @impl true
  def execute(%State{chars: chars} = state, [{:register, :index, :cursor} = register]) do
    {current, state} = State.get_register(state, register)
    new_value = if current == length(chars), do: 0, else: current + 1
    State.put_register(state, register, new_value)
  end

  def execute(%State{} = state, [register]) when is_index_register(register) do
    {current, state} = State.get_register(state, register)
    State.put_register(state, register, current + 1)
  end
end
