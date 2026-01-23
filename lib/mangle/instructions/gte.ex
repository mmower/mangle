defmodule Mangle.Instructions.Gte do
  @moduledoc """
  Implments the `gte` instruction to compare char or index values.

  # Syntax
    gt i1, 0        # compare value in i1 with 0

  # Operation
  If the register value is greater than, or equal to, the operand, set the
  vm_flag to true, otherwise false.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :gte

  @impl true
  def execute(%State{} = state, [register, operand]) do
    {r_value, %State{} = state} = State.get_register(state, register)
    {o_value, %State{} = state} = State.resolve_value(state, operand)
    %State{state | vm_flag: r_value >= o_value}
  end
end
