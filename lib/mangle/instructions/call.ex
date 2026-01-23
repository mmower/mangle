defmodule Mangle.Instructions.Call do
  @moduledoc """
  Implements the `call` subroutine call instruction.

  # Syntax
    call label
    ...
    label:

  # Operation
  If the VM call stack size will be exceeded this sets the VM error flag
  otherwise it pushes the return address onto the call stack and set the
  PC to the target address.
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :call

  @doc """
  Executes the call instruction.
  """
  @impl true
  def execute(%State{call_stack: stack, max_stack_depth: max} = state, _args)
      when length(stack) >= max do
    %State{state | error: "call: maximum call depth (#{max}) exceeded"}
  end

  def execute(%State{pc: pc, call_stack: stack} = state, [{:integer, target_pc}]) do
    return_addr = pc + 1
    %State{state | pc: target_pc - 1, call_stack: [return_addr | stack]}
  end
end
