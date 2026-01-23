defmodule Mangle.Instructions.CallOk do
  @moduledoc """
  Implements the `call_ok` conditional subroutine call instruction.

  # Syntax
      call_ok label

      ...

      label

  # Operation
  If the VM vm_flag is false, pushes the return address (current pc + 1) onto
  the call stack, then jumps to the target label, otherwise a nop.
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :call_ok

  @impl true
  def execute(%State{vm_flag: false} = state, _opts) do
    state
  end

  def execute(%State{call_stack: stack, max_stack_depth: max} = state, _opts)
      when length(stack) >= max do
    %State{state | error: "call_ok: maximum call depth (#{max}) exceeded"}
  end

  def execute(%State{pc: pc, call_stack: stack} = state, [{:integer, target_pc}]) do
    return_addr = pc + 1
    %State{state | pc: target_pc - 1, call_stack: [return_addr | stack]}
  end
end
