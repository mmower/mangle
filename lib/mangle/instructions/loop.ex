defmodule Mangle.Instructions.Loop do
  @moduledoc """
  Implements the `loop` instruction that does a counter based loop to a
  label.

  # Syntax
  loop i0, label

  # Example
    start:
      load i0, 1
      load i1, 7
    mul_by_2:
      mul i0, 2
      loop i1, mul_by_2
      eq i0, 128

  # Operation
  Decrements the value of the given register. If it reaches zero it is treated
  as a nop, otherwise it jumps to the given label. In the given example it
  loops 7 times.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :loop

  @impl true
  def execute(%State{} = state, [counter, {:integer, target_pc}]) do
    {value, %State{} = state} = State.get_register(state, counter)
    value = value - 1
    %State{} = state = State.put_register(state, counter, value)

    if value == 0 do
      state
    else
      %State{state | pc: target_pc - 1}
    end
  end
end
