defmodule Mangle.Instructions.Gt do
  @moduledoc """
  Implments the `gt` instruction to compare char or index values.

  # Syntax
    gt i1, 0        # compare value in i1 with 0
    gt i1, i2       # compare value in i1 with value in i2

  # Operation
  If the register value is strictly greater than the operand, set the vm_flag
  to true, otherwise false.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :gt

  @impl true
  def execute(%State{} = state, [register, operand]) do
    {r_value, %State{} = state} = State.get_register(state, register)
    {o_value, %State{} = state} = State.resolve_value(state, operand)
    %State{state | vm_flag: r_value > o_value}
  end
end
