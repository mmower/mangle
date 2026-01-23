defmodule Mangle.Instructions.Add do
  @moduledoc """
  Implements the `add` instruction to add a value to an index register.

  # Syntax
    add i0, 2
    add i0, w.len
    add i0, i1

  # Operation
  Adds a value to index register where that value can be an immediate value (2),
  a property (w.len), or another index-compatible register (i1)
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :add

  @doc """
  Executes the add instruction.

  Arguments are the target register and the value spec describing the
  source operand.

  Pushes the value of the target register plus the resolved operand
  value back to the target register.
  """

  @impl true
  def execute(%State{} = state, [register, value]) do
    {current, state} = State.get_register(state, register)
    {operand, state} = State.resolve_value(state, value)
    State.put_register(state, register, current + operand)
  end
end
