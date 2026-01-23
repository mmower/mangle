defmodule Mangle.Instructions.Div do
  @moduledoc """
  Implements the `div` instruction to divide the value in an index register by
  an operand.

  # Syntax
    div i0, 2           # divide value in i0 by 2 and assign to i0
    div i1, i2          # divide value in i1 by value in i2 and assign to i1

  # Operation
  Performs a divide operation. Division by zero sets the VM error.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :div

  @impl true
  def execute(%State{} = state, [register, value]) do
    {current, state} = State.get_register(state, register)
    {operand, state} = State.resolve_value(state, value)

    if operand == 0 do
      State.set_error(state, "divide-by-zero")
    else
      State.put_register(state, register, div(current, operand))
    end
  end
end
