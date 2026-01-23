defmodule Mangle.Instructions.Xor do
  @moduledoc """
  Implements the `xor` instruction for logical exclusive disjunction.

  # Syntax
    xor f0, f1

  # Operation
  Calculates the logical exclusive disjunction of the truth values of the two
  registers and puts the result in the first register. In the example:
    f0 = (f0 && !f1) || (!f0 && f1)
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :xor

  @impl true
  def execute(%State{} = state, [reg1, reg2]) do
    {flag1, state} = State.get_register(state, reg1)
    {flag2, state} = State.get_register(state, reg2)
    State.put_register(state, reg1, flag1 != flag2)
  end
end
