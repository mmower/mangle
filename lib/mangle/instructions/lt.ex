defmodule Mangle.Instructions.Lt do
  @moduledoc """
  Implments the `lt` instruction to compare char or index values.

  # Syntax
    lt i1, 2        # compare value in i1 with 2
    lt i2, i0       # compare value in i2 with value in i0

  # Operation
  If the register value is strictly less than the operand, set the vm_flag
  to true, otherwise false.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :lt

  @impl true
  def execute(%State{} = state, [register, operand]) do
    {r_value, %State{} = state} = State.get_register(state, register)
    {o_value, %State{} = state} = State.resolve_value(state, operand)
    %State{state | vm_flag: r_value < o_value}
  end
end
