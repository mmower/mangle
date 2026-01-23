defmodule Mangle.Instructions.JmpOk do
  @moduledoc """
  Implements the `jmp_ok` instruction to conditionally jmp.

  # Syntax
    jmp_ok label
    ...
    label:

  # Operation
  If the VM vm_flag is true, set the program counter to the target. Otherwise
  a nop.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :jmp_ok

  @impl true
  def execute(%State{vm_flag: true} = state, [{:integer, target_pc}]) do
    %State{state | pc: target_pc - 1}
  end

  def execute(%State{} = state, _args) do
    state
  end
end
