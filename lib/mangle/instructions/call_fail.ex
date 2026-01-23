defmodule Mangle.Instructions.CallFail do
  @moduledoc """
  Implements the `call_fail` conditional  subroutine call instruction.

  # Syntax
    call_fail label
    ...
    label:

  # Operation
  If the VM's vm_flag is false, pushes the return address (current pc + 1) onto
  the call stack, then jumps to the target label, otherwise a nop.

  The target is decremented by 1 because the runner adds 1 after each instruction.
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :call_fail

  @doc """
  Executes the call_fail instruction.

  Where the maximum stack length has been exceeded it sets the VM error
  otherwise it pushes the returned adress onto the call stack and sets
  the VM pc to the target address -1 (because the VM will increment PC
  before continuing).
  """

  @impl true
  def execute(%State{vm_flag: true} = state, _args) do
    state
  end

  def execute(%State{call_stack: stack, max_stack_depth: max} = state, _args)
      when length(stack) >= max do
    %State{state | error: "call_fail: maximum call depth (#{max}) exceeded"}
  end

  def execute(%State{pc: pc, call_stack: stack} = state, [{:integer, target_pc}]) do
    return_addr = pc + 1
    %State{state | pc: target_pc - 1, call_stack: [return_addr | stack]}
  end
end
