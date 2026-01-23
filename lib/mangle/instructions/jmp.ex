defmodule Mangle.Instructions.Jmp do
  @moduledoc """
  Implements the `jmp` instruction to jmp.

  # Syntax
    jmp label
    ...
    label:

  # Operation
  Set the program counter to the target.
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :jmp

  @impl true
  def execute(%State{} = state, [{:integer, target_pc}]) do
    %State{state | pc: target_pc - 1}
  end
end
