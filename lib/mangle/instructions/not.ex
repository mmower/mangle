defmodule Mangle.Instructions.Not do
  @moduledoc """
  Implements the `not` instruction for logical negation.

  # Syntax
    not f0

  # Operation
  Computes the negation of a flag register.
  In the example f0 = !f0
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :not

  @impl true
  def execute(%State{} = state, [register]) do
    {flag, state} = State.get_register(state, register)
    State.put_register(state, register, !flag)
  end
end
