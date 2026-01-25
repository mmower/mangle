defmodule Mangle.Instructions.JmpTable do
  @moduledoc """
  Implements the jmp_table opcode

  Syntax:
    jmp_table i0, label1, label2, label3, ...

  Operation:
    Jumps to a label based on the index supplied as the first argument
    0 -> label1
    1 -> label2
    3 -> label3

    If there is no label corresponding to the index then execution proceeds
    to the next instruction.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :jmp_table

  @impl true
  def execute(%State{} = state, [index, targets]) do
    {index, state} = State.resolve_value(state, index)

    case Enum.at(targets, index) do
      nil ->
        state

      {:integer, target_pc} ->
        %{state | pc: target_pc - 1}
    end
  end
end
