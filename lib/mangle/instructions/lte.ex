defmodule Mangle.Instructions.Lte do
  @moduledoc """
  Implments the `lte` instruction to compare char or index values.

  # Syntax
    lte i1, 0         # compare value in i1 with 0
    lte c, i0         # compare value in c with value in i0

  # Operation
  If the register value is less than, or equal to, the operand, set the
  vm_flag to true, otherwise false.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :lte

  @impl true
  def execute(%State{} = state, [register, operand]) do
    {r_value, %State{} = state} = State.get_register(state, register)
    {o_value, %State{} = state} = State.resolve_value(state, operand)
    %State{state | vm_flag: r_value <= o_value}
  end
end
