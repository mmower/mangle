defmodule Mangle.Instructions.Sub do
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :sub

  @impl true
  def execute(%State{} = state, [register, value]) do
    {current, state} = State.get_register(state, register)
    {operand, state} = State.resolve_value(state, value)
    State.put_register(state, register, current - operand)
  end
end
