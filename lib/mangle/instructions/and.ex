defmodule Mangle.Instructions.And do
  @moduledoc """
  Implements the `and` instruction for logical conjunction.

  # Syntax
    and f0, f1

  # Operation
  Computes the conjunction of the two flag registers places it in the first
  register. In the example f0 = f0 && f1
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :and

  @impl true
  def execute(%State{} = state, [reg1, reg2]) do
    {flag1, state} = State.get_register(state, reg1)
    {flag2, state} = State.get_register(state, reg2)
    State.put_register(state, reg1, flag1 && flag2)
  end
end
