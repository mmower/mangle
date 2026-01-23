defmodule Mangle.Instructions.Halt do
  @moduledoc """
  Implements the `halt` instruction to halt the vm.

  # Syntax
    halt            # Implicitly sets exit code to 0
    halt 1          # Sets exit code to 1
    halt i0         # Sets exit code to value of i0

  # Operation
  Halts program execution with an optional exit code.

  This instruction signals the runner to stop executing and return the current state.
  The exit code is stored in `state.exit_code`.
  """
  @behaviour Mangle.Instruction

  alias Mangle.VM.State

  @impl true
  def opcode, do: :halt

  @impl true
  @spec execute(State.t(), keyword()) :: State.t()
  def execute(%State{} = state, [exit_code]) do
    {exit_code, %State{} = state} = State.resolve_value(state, exit_code)
    %State{state | halted: true, exit_code: exit_code}
  end
end
