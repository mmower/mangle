defmodule Mangle.Instructions.Mod do
  @moduledoc """
  Implements the `mod` instruction to set an index register to the remainder
  value after dividing by the operand.

  # Syntax
    mod i0, 2
    mod c, s0.len

  # Operation
  Calculates the modulus of the index register and the operand and assign the
  value to the register.

  If the operand is zero the VM error is set.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :mod

  @impl true
  def execute(%State{} = state, [register, value]) do
    {current, state} = State.get_register(state, register)
    {operand, state} = State.resolve_value(state, value)

    if operand == 0 do
      State.set_error(state, "divide-by-zero")
    else
      State.put_register(state, register, rem(current, operand))
    end
  end
end
