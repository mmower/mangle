defmodule Mangle.Instructions.JmpFail do
  @moduledoc """
  Implements the `jmp_fail` instruction to conditionally jmp.

  # Syntax
    jmp_fail label
    ...
    label:

  # Operation
  If the VM vm_flag is false, set the program counter to the target. Otherwise
  a nop.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :jmp_fail

  @impl true
  def execute(%State{vm_flag: false} = state, [{:integer, target_pc}]) do
    %State{state | pc: target_pc - 1}
  end

  def execute(%State{} = state, _args) do
    state
  end
end
