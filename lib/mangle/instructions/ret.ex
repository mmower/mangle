defmodule Mangle.Instructions.Ret do
  @moduledoc """
  Return from subroutine instruction.

  Pops the return address from the call stack and jumps to it.
  The address is decremented by 1 because the runner adds 1 after
  each instruction.

  Sets error if the call stack is empty.

  ## Options

  None.

  ## Example

      iex> state = %Mangle.VM.State{pc: 15, call_stack: [6, 3], max_stack_depth: 256}
      iex> result = Mangle.Instructions.Ret.execute(state, [])
      iex> result.pc
      5
      iex> result.call_stack
      [3]
  """

  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :ret

  @impl true
  @spec execute(State.t(), keyword()) :: State.t()
  def execute(%State{call_stack: []} = state, _opts) do
    %State{state | error: "ret: call stack is empty"}
  end

  def execute(%State{call_stack: [return_addr | rest]} = state, _opts) do
    %State{state | pc: return_addr - 1, call_stack: rest}
  end
end
